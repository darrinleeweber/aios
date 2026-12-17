// BillingStore.swift — SwiftUI store for provider-neutral checkout flow.
//
// Talks to the TypeScript control-plane API (services/control-plane-api).
// Never handles card numbers or CVC values: all payment details stay with
// the provider's hosted checkout opened in the browser.

import Foundation
import AppKit
import SwiftUI

/// A provider supported by the control-plane API.
enum PaymentProvider: String, CaseIterable, Identifiable {
    case yoco = "yoco"
    case paypal = "paypal"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .yoco: return "Yoco (Card / EFT)"
        case .paypal: return "PayPal (Subscriptions)"
        }
    }

    var symbol: String {
        switch self {
        case .yoco: return "creditcard.fill"
        case .paypal: return "dollarsign.circle.fill"
        }
    }
}

/// Provider availability reported by the control plane.
struct ProviderAvailability: Codable {
    let enabled: Bool
    let sandbox: Bool
}

struct ProvidersResponse: Codable {
    let providers: [String: ProviderAvailability]
    let tiers: [String]
}

/// Response from POST /api/billing/checkout.
struct CheckoutResponse: Codable {
    let checkoutUrl: String?
    let approvalUrl: String?
    let subscriptionId: String?
    let checkoutId: String?
    let provider: String?
    let tier: String?
    let reference: String?

    /// The URL to open in the browser, whether a Yoco checkout or PayPal approval URL.
    var hostedURL: String? { checkoutUrl ?? approvalUrl }
}

/// Entitlements returned by GET /api/billing/entitlements/:customerId.
struct EntitlementsResponse: Codable {
    let customerId: String
    let tier: String?
    let status: String?
    let appAccess: [String]?
    let provider: String?

    enum CodingKeys: String, CodingKey {
        case customerId = "customerId"
        case tier, status, provider
        case appAccess = "appAccess"
    }
}

/// Errors from the billing API.
struct BillingAPIError: Error, LocalizedError {
    let status: Int
    let message: String

    var errorDescription: String? { "Billing API error (\(status)): \(message)" }
}

/// Subscription status for display in the app.
enum SubscriptionStatus: String {
    case none = "No subscription"
    case pending = "Pending payment"
    case active = "Active"
    case trialing = "Trialing"
    case pastDue = "Past due"
    case paused = "Paused"
    case cancelled = "Cancelled"
    case expired = "Expired"

    static func from(_ raw: String?) -> SubscriptionStatus {
        guard let raw else { return .none }
        switch raw.lowercased() {
        case "pending": return .pending
        case "active": return .active
        case "trialing": return .trialing
        case "past_due": return .pastDue
        case "paused": return .paused
        case "cancelled": return .cancelled
        case "expired": return .expired
        default: return .none
        }
    }
}

/// Main-actor store managing checkout state, provider selection, browser
/// opening, return handling, and entitlement refresh.
@MainActor
final class BillingStore: ObservableObject {
    // Configuration
    private let baseURL: String

    // Published state
    @Published var availableProviders: [PaymentProvider] = []
    @Published var isLoadingProviders = false
    @Published var isCreatingCheckout = false
    @Published var checkoutLoadingMessage = ""
    @Published var selectedProvider: PaymentProvider = .yoco
    @Published var statusMessage = ""
    @Published var lastError: String?
    @Published var subscriptionStatus: SubscriptionStatus = .none
    @Published var entitlements: EntitlementsResponse?
    @Published var pendingCheckoutURL: URL?

    /// Customer ID is stored locally after first checkout; the API uses it to
    /// look up entitlements on refresh.
    @Published var customerId: String {
        didSet { UserDefaults.standard.set(customerId, forKey: Self.customerIdKey) }
    }

    private static let customerIdKey = "r3mac.billing.customerId"

    init(baseURL: String? = nil) {
        self.baseURL = baseURL ?? ProcessInfo.processInfo.environment["R3MAC_API_BASE"]
            ?? "http://127.0.0.1:3000"
        self.customerId = UserDefaults.standard.string(forKey: Self.customerIdKey) ?? ""
    }

    // MARK: - Provider discovery

    func loadProviders() async {
        isLoadingProviders = true
        defer { isLoadingProviders = false }
        do {
            let response: ProvidersResponse = try await get("/api/billing/providers")
            let enabled = PaymentProvider.allCases.filter { response.providers[$0.rawValue]?.enabled == true }
            availableProviders = enabled
            if let first = enabled.first { selectedProvider = first }
            statusMessage = enabled.isEmpty
                ? "No payment providers are configured on the control plane"
                : "Available providers: \(enabled.map(\.displayName).joined(separator: ", "))"
            lastError = nil
        } catch {
            handleError(error, context: "loading providers")
        }
    }

    // MARK: - Checkout

    /// Creates a hosted checkout via the provider-neutral API and opens it in
    /// the default browser. No card details are collected in the app.
    func startCheckout(tier: String, email: String? = nil) async {
        guard !tier.isEmpty else {
            lastError = "Please select a tier first"
            return
        }
        isCreatingCheckout = true
        checkoutLoadingMessage = "Creating \(selectedProvider.displayName) checkout…"
        lastError = nil
        defer {
            isCreatingCheckout = false
            checkoutLoadingMessage = ""
        }

        var body: [String: String] = [
            "tier": tier,
            "provider": selectedProvider.rawValue,
        ]
        if let email, !email.isEmpty { body["customerEmail"] = email }

        do {
            let response: CheckoutResponse = try await post("/api/billing/checkout", body: body)
            guard let urlString = response.hostedURL, let url = URL(string: urlString) else {
                throw BillingAPIError(status: 0, message: "Checkout URL missing from response")
            }
            pendingCheckoutURL = url
            NSWorkspace.shared.open(url) // Hosted checkout — no card data in app
            statusMessage = "Opened \(selectedProvider.displayName) checkout in your browser. Return here after payment, then refresh status."
            if let subscriptionId = response.subscriptionId {
                // Remember the local subscription reference for status polling.
                customerId = subscriptionId
            }
        } catch {
            handleError(error, context: "creating checkout")
        }
    }

    // MARK: - Post-payment refresh

    /// Refreshes entitlements from the control plane. The webhook is
    /// authoritative — this call only reads the resulting state; it never
    /// grants access based on the browser return URL alone.
    func refreshEntitlements() async {
        guard !customerId.isEmpty else {
            statusMessage = "Complete a checkout first — no local subscription to refresh"
            return
        }
        do {
            let response: EntitlementsResponse = try await get("/api/billing/entitlements/\(customerId)")
            entitlements = response
            subscriptionStatus = SubscriptionStatus.from(response.status)
            statusMessage = "Subscription status: \(subscriptionStatus.rawValue)"
            lastError = nil
        } catch {
            handleError(error, context: "refreshing entitlements")
        }
    }

    /// Convenience: the unlocked app IDs from the latest entitlements.
    var unlockedAppIDs: [String] {
        entitlements?.appAccess ?? []
    }

    var hasActiveEntitlement: Bool {
        subscriptionStatus == .active || subscriptionStatus == .trialing || subscriptionStatus == .pastDue
    }

    // MARK: - Networking helpers

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try await request(method: "GET", path: path, body: nil)
    }

    private func post<T: Decodable>(_ path: String, body: [String: String]) async throws -> T {
        try await request(method: "POST", path: path, body: body)
    }

    private func request<T: Decodable>(method: String, path: String, body: [String: String]?) async throws -> T {
        guard let url = URL(string: baseURL + path) else {
            throw BillingAPIError(status: 0, message: "Invalid API base URL: \(baseURL)")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        let status = http?.statusCode ?? 0
        guard (200...299).contains(status) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
                ?? String(data: data, encoding: .utf8) ?? "Unknown error"
            throw BillingAPIError(status: status, message: message)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func handleError(_ error: Error, context: String) {
        if let apiError = error as? BillingAPIError {
            lastError = apiError.errorDescription
            statusMessage = "Failed \(context): \(apiError.localizedDescription)"
        } else {
            lastError = error.localizedDescription
            statusMessage = "Failed \(context): \(error.localizedDescription)"
        }
    }
}
