import SwiftUI
import AppKit

@main
struct R3macLearnerHubApp: App {
    @StateObject private var store = HubStore()

    var body: some Scene {
        WindowGroup("r3mac Learner Hub v3.2.0") {
            MainWorkspaceView()
                .environmentObject(store)
                .frame(minWidth: 1120, minHeight: 740)
                .preferredColorScheme(.dark)
        }
    }
}

final class HubStore: ObservableObject {
    @Published var selectedTab: HubTab = .home
    @Published var selectedTier: SubscriptionTier = .student
    @Published var isLiteMode: Bool = false
    @Published var report: CheckReport = .defaultPass
    @Published var statusMessage: String = "System Health: Operational"

    func runGoCheck(simulateLite: Bool = false) {
        isLiteMode = simulateLite
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        var args = ["go", "run", ".", "check", "--manifest", "../scripts/r3mac_manifest.json"]
        if simulateLite {
            args += ["--ram", "8", "--disk", "40", "--tokens", "9"]
        }
        process.arguments = args
        process.currentDirectoryURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .deletingLastPathComponent()
            .appendingPathComponent("engine-go")

        let pipe = Pipe()
        process.standardOutput = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let decoded = try? JSONDecoder().decode(CheckReport.self, from: data) {
                DispatchQueue.main.async {
                    self.report = decoded
                    self.isLiteMode = decoded.useServerAI
                    self.statusMessage = decoded.useServerAI
                        ? "Health: Lite • Server AI Active"
                        : "System Health: Operational"
                }
                return
            }
        } catch {
            // Fallback when running standalone outside workspace
        }

        if simulateLite {
            report = CheckReport(
                grade: "LITE",
                tokensSec: 9,
                recommendedTier: "student",
                recommendedModel: "llama3.2:3b",
                modelSize: "2.0GB",
                quant: "Offloaded to agency-r3mac.node",
                engineArtifact: "Llama-3.2-3B-Instruct-Q4_K_M.gguf",
                useServerAI: true,
                serverNode: "agency-r3mac.node",
                serverEndpoint: "http://192.168.1.101:11434",
                serverTokensSec: 28,
                system: .init(arch: "x86_64", ramGB: 8, freeDiskGB: 40, totalDiskGB: 256, macOSVersion: "macOS 14.5", tokensSec: 9)
            )
            statusMessage = "Health: Lite • Server AI Active"
        } else {
            report = .defaultPass
            statusMessage = "System Health: Operational"
        }
    }

    func openWhatsApp(tag: String) {
        let encoded = tag.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? tag
        if let url = URL(string: "https://wa.me/27620460983?text=\(encoded)") {
            NSWorkspace.shared.open(url)
        }
    }
}

struct MainWorkspaceView: View {
    @EnvironmentObject var store: HubStore

    private let bg = Color(red: 0.043, green: 0.059, blue: 0.078)
    private let panel = Color(red: 0.067, green: 0.086, blue: 0.114)
    private let card = Color(red: 0.086, green: 0.110, blue: 0.141)
    private let cyan = Color(red: 0.0, green: 0.898, blue: 1.0)
    private let amber = Color(red: 0.961, green: 0.620, blue: 0.043)

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().background(Color.white.opacity(0.08))
            HStack(spacing: 0) {
                sidebar
                Divider().background(Color.white.opacity(0.08))
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch store.selectedTab {
                        case .home:
                            homeDashboard
                        case .check:
                            checkDashboard
                        default:
                            homeDashboard
                        }
                    }
                    .padding(26)
                }
                .background(bg)
            }
            Divider().background(Color.white.opacity(0.08))
            statusFooter
        }
        .background(bg)
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "hexagon.fill")
                    .foregroundColor(cyan)
                    .font(.title2)
                Text("r3mac Learner Hub")
                    .font(.headline)
                Text(store.isLiteMode ? "Lite Tier" : "\(store.selectedTier.title) Tier")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(store.isLiteMode ? amber.opacity(0.2) : cyan.opacity(0.18))
                    .foregroundColor(store.isLiteMode ? amber : cyan)
                    .clipShape(Capsule())
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach([HubTab.home, .check, .agency, .billing]) { tab in
                    Button(tab.rawValue) {
                        store.selectedTab = tab
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(store.selectedTab == tab ? cyan : Color.clear)
                    .foregroundColor(store.selectedTab == tab ? .black : .secondary)
                    .cornerRadius(6)
                }
            }
            .padding(4)
            .background(card)
            .cornerRadius(8)
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(store.isLiteMode ? amber : Color.green)
                    .frame(width: 8, height: 8)
                Text(store.isLiteMode ? "Health: Lite • Server AI Active" : "Health: Pass")
                    .font(.caption.bold())
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(card)
            .clipShape(Capsule())
        }
        .padding(.horizontal, 18)
        .frame(height: 56)
        .background(panel)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("NAVIGATION")
                .font(.caption2.bold())
                .foregroundColor(.secondary)
                .padding(.horizontal, 10)
                .padding(.top, 12)

            ForEach(HubTab.allCases) { tab in
                Button {
                    store.selectedTab = tab
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tab.systemImage)
                        Text(tab.rawValue)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(store.selectedTab == tab ? cyan : Color.clear)
                    .foregroundColor(store.selectedTab == tab ? .black : .primary)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(10)
        .frame(width: 210)
        .background(panel)
    }

    private var homeDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.selectedTier == .business ? "Business Tier Dashboard" : "Home Dashboard")
                        .font(.largeTitle.bold())
                    Text("Welcome back — continue learning and building with your tools")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(store.isLiteMode ? "Switch to Pass Mac" : "Simulate Lite Mac") {
                    store.runGoCheck(simulateLite: !store.isLiteMode)
                }
                .buttonStyle(.bordered)
                Button("New Project +") {
                    store.openWhatsApp(tag: "NEW_PROJECT")
                }
                .buttonStyle(.borderedProminent)
                .tint(cyan)
            }

            if store.isLiteMode {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your Mac is Lite — AI runs on Agency Server")
                            .font(.headline)
                            .foregroundColor(amber)
                        Text("Fast, No Fan, No Overheat — offloading intensive AI tasks to agency-r3mac.node (28 tokens/sec).")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Connect to Server") {
                        store.openWhatsApp(tag: "CONNECT_SERVER")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(amber)
                }
                .padding(16)
                .background(amber.opacity(0.14))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(amber.opacity(0.5), lineWidth: 1))
                .cornerRadius(12)
            }

            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Apps").font(.title3.bold())
                    let unlocked = LearnerAppTile.catalog.filter { store.selectedTier.unlockedAppIDs.contains($0.id) }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(unlocked) { item in
                            VStack(spacing: 8) {
                                if store.isLiteMode {
                                    Text("Server AI")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(amber.opacity(0.2))
                                        .foregroundColor(amber)
                                        .cornerRadius(4)
                                }
                                Image(systemName: item.symbol)
                                    .font(.title2)
                                    .foregroundColor(store.isLiteMode ? amber : cyan)
                                Text(item.name).font(.headline)
                                Text(store.selectedTier == .business ? item.businessSubtitle : item.subtitle)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(16)
                            .background(card)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
                            .cornerRadius(12)
                        }
                    }

                    let locked = LearnerAppTile.catalog.filter { !store.selectedTier.unlockedAppIDs.contains($0.id) }
                    if !locked.isEmpty {
                        Text("Locked Apps").font(.title3.bold()).padding(.top, 6)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                            ForEach(locked) { item in
                                Button {
                                    store.openWhatsApp(tag: "UNLOCK_\(item.id.uppercased())")
                                } label: {
                                    VStack(spacing: 8) {
                                        Image(systemName: "lock.fill")
                                            .foregroundColor(.secondary)
                                        Text(item.name).font(.headline)
                                        Text("Locked • Upgrade to unlock")
                                            .font(.caption2)
                                            .foregroundColor(cyan)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(16)
                                    .background(card.opacity(0.65))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
                                    .cornerRadius(12)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Tier Selector").font(.title3.bold())
                    ForEach(SubscriptionTier.allCases) { tier in
                        Button {
                            store.selectedTier = tier
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(tier.title).font(.headline)
                                    Spacer()
                                    Image(systemName: store.selectedTier == tier ? "largecircle.fill.circle" : "circle")
                                        .foregroundColor(cyan)
                                }
                                Text(tier.subtitle).font(.caption).foregroundColor(.secondary)
                                Text(tier.priceLabel).font(.caption.bold()).foregroundColor(cyan)
                            }
                            .padding(12)
                            .background(store.selectedTier == tier ? cyan.opacity(0.1) : card)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(store.selectedTier == tier ? cyan : Color.white.opacity(0.08), lineWidth: 1))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                    Button("Upgrade Tier") {
                        store.openWhatsApp(tag: "UPGRADE_\(store.selectedTier.rawValue.uppercased())")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(cyan)
                    .frame(maxWidth: .infinity)
                }
                .padding(16)
                .frame(width: 280)
                .background(panel)
                .cornerRadius(14)
            }
        }
    }

    private var checkDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Check Your Mac").font(.largeTitle.bold())
                    Text("Run a quick system check to get model recommendations for your Mac")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Run Bench") {
                    store.runGoCheck(simulateLite: false)
                }
                .buttonStyle(.borderedProminent)
                .tint(cyan)
            }

            HStack(spacing: 14) {
                specCard(title: "RAM", value: "\(store.report.system.ramGB) GB", badge: "Detected • \(store.report.system.arch)")
                specCard(title: "Free Disk", value: "\(store.report.system.freeDiskGB) GB", badge: "Available of \(store.report.system.totalDiskGB) GB")
                specCard(title: "macOS Version", value: store.report.system.macOSVersion, badge: "Latest • Up to date")
            }

            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Benchmark Result").foregroundColor(.secondary)
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(store.report.tokensSec)")
                            .font(.system(size: 48, weight: .bold))
                            .foregroundColor(cyan)
                        Text("tokens/sec").font(.title3).foregroundColor(.secondary)
                    }
                    Text("Recommended Tier: \(store.report.recommendedTier.capitalized)")
                        .font(.subheadline.bold())
                }
                Spacer()
                Text(store.report.grade)
                    .font(.headline.bold())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(store.report.useServerAI ? amber.opacity(0.2) : Color.green.opacity(0.2))
                    .foregroundColor(store.report.useServerAI ? amber : Color.green)
                    .clipShape(Capsule())
                Spacer()
                VStack(alignment: .leading, spacing: 8) {
                    Text("Recommended Model").font(.caption).foregroundColor(.secondary)
                    Text(store.report.recommendedModel).font(.title2.bold()).foregroundColor(cyan)
                    Text("\(store.report.modelSize) • \(store.report.quant)").font(.caption).foregroundColor(.secondary)
                    Button("Install") {
                        store.selectedTab = .install
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(cyan)
                }
                .padding(16)
                .background(card)
                .cornerRadius(12)
            }
            .padding(20)
            .background(panel)
            .cornerRadius(14)
        }
    }

    private func specCard(title: String, value: String, badge: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Text(value).font(.title2.bold())
            Text(badge).font(.caption2).padding(.horizontal, 8).padding(.vertical, 3).background(card).cornerRadius(6)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(panel)
        .cornerRadius(12)
    }

    private var statusFooter: some View {
        HStack {
            Text("● \(store.statusMessage)")
                .foregroundColor(store.isLiteMode ? amber : .green)
            Text("RAM: \(store.report.system.ramGB)GB")
            Text("Storage: \(store.report.system.freeDiskGB)/\(store.report.system.totalDiskGB)GB")
            Spacer()
            Text("Manifest v3.2.0 • Auto-sync ON")
            Button("Update") { store.selectedTab = .update }.buttonStyle(.bordered)
            Button("Repair") { store.selectedTab = .health }.buttonStyle(.bordered)
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .padding(.horizontal, 18)
        .frame(height: 40)
        .background(panel)
    }
}
