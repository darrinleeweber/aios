import SwiftUI
import R3macModels

/// Store for manifest-driven data: manifest, tier pricing, app catalog, grading rules.
@MainActor
final class ManifestStore: ObservableObject {
    @Published var manifest: Manifest?
    @Published var tierPricing: [SubscriptionTier: TierPricing] = [:]
    @Published var appCatalog: [LearnerAppTile] = LearnerAppTile.catalog
    @Published var gradingRules: GradingRules = GradingRules(
        machineGrades: [:],
        baseValuesZAR: [:]
    )

    struct TierPricing {
        let label: String
        let price: String
        let subtitle: String
        let unlockedApps: [String]
    }

    func loadManifest() {
        guard let url = Bundle.main.url(forResource: "r3mac_manifest", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(Manifest.self, from: data) else {
            // Fallback to hardcoded defaults if manifest not found
            self.manifest = nil
            self.gradingRules = GradingRules(
                machineGrades: [
                    "A+": MachineGrade(label: "Pristine / AI-Ready", multiplier: 1.1, criteria: "Native Sequoia support, SSD Health >95%, No cosmetic wear."),
                    "A": MachineGrade(label: "Revive Grade", multiplier: 1.0, criteria: "OCLP Sequoia, SSD Health >80%, Minor cosmetic wear."),
                    "B": MachineGrade(label: "Learner Grade", multiplier: 0.8, criteria: "Functional, Battery cycles >500, Staingate/Minor dents."),
                    "C": MachineGrade(label: "Project Grade", multiplier: 0.5, criteria: "Needs hardware repair.")
                ],
                baseValuesZAR: [
                    "mbp_13_2015": 3500,
                    "mbp_13_2017": 5200,
                    "mbp_15_2015": 5500,
                    "imac_27_2015": 8500,
                    "mba_13_2017": 3200
                ]
            )
            self.tierPricing = [
                .student: TierPricing(label: "Student", price: "Free / One-Time Setup", subtitle: "Basic access to Study, Write, Research, Revise & Create", unlockedApps: Array(SubscriptionTier.student.unlockedAppIDs)),
                .personal: TierPricing(label: "Personal", price: "R249 / month", subtitle: "Access all core apps + GIMP, Krita & AI Workflows", unlockedApps: Array(SubscriptionTier.personal.unlockedAppIDs)),
                .business: TierPricing(label: "Business", price: "R499 / month", subtitle: "Full workstation + Zoho Books, Admin Panel & Proxmox-ready", unlockedApps: Array(SubscriptionTier.business.unlockedAppIDs)),
                .agency: TierPricing(label: "Agency / Server", price: "Custom Fleet", subtitle: "Multi-Mac management & agency-r3mac.node cluster", unlockedApps: Array(SubscriptionTier.agency.unlockedAppIDs))
            ]
            return
        }

        self.manifest = decoded
        self.gradingRules = decoded.gradingRules

        // Populate tierPricing from manifest tiers dictionary
        self.tierPricing = [:]
        for (key, tierSpec) in decoded.tiers {
            if let tier = tier(forKey: key, from: decoded) {
                self.tierPricing[tier] = TierPricing(
                    label: tierSpec.label,
                    price: tierSpec.priceLabel,
                    subtitle: tierSpec.description,
                    unlockedApps: tierSpec.tilesUnlocked
                )
            }
        }

        // Rebuild app catalog from manifest apps, respecting minTier
        if let apps = decoded.apps as? [AppSpec] {
            var rebuilt: [LearnerAppTile] = []
            let symbolMap: [String: String] = [
                "study": "book.fill", "write": "square.and.pencil", "research": "magnifyingglass",
                "revise": "arrow.triangle.2.circlepath", "create": "sparkles", "gimp": "photo.on.rectangle",
                "krita": "paintbrush.pointed.fill", "workflows": "point.3.connected.trianglepath.dotted",
                "zoho": "doc.text.fill", "invoices": "receipt.fill", "clients": "person.3.fill",
                "admin": "shield.lefthalf.filled"
            ]
            for app in apps {
                if let tier = tier(forKey: app.minTier, from: decoded), let symbol = symbolMap[app.id] {
                    rebuilt.append(.init(id: app.id, name: app.name, subtitle: app.subtitle,
                                        businessSubtitle: app.businessSubtitle, symbol: symbol, minTier: tier))
                }
            }
            self.appCatalog = rebuilt.isEmpty ? LearnerAppTile.catalog : rebuilt
        }
    }

    /// Manifest-driven version gating. Returns true if the running app version
    /// is below `force_update_below`.
    var requiresForcedUpdate: Bool {
        guard let threshold = manifest?.forceUpdateBelow,
              let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else {
            return false
        }
        return compareVersions(appVersion, threshold) < 0
    }

    private func compareVersions(_ a: String, _ b: String) -> Int {
        let lhs = a.split(separator: ".").compactMap { Int($0) }
        let rhs = b.split(separator: ".").compactMap { Int($0) }
        for i in 0..<max(lhs.count, rhs.count) {
            let l = i < lhs.count ? lhs[i] : 0
            let r = i < rhs.count ? rhs[i] : 0
            if l != r { return l < r ? -1 : 1 }
        }
        return 0
    }

    private func tier(forKey key: String, from manifest: Manifest) -> SubscriptionTier? {
        switch key.lowercased() {
        case "free": return nil // .free tier not in SubscriptionTier enum yet
        case "student": return .student
        case "personal": return .personal
        case "business": return .business
        case "agency": return .agency
        default: return nil
        }
    }
}
