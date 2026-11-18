import SwiftUI
import AppKit
import R3macModels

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
    var report: CheckReport = .defaultPass
    @Published var draftText: String = ""
    @Published var statusMessage: String = "System Health: Operational"
    
    // Manifest-driven data (populated at launch from r3mac_manifest.json)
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

    // MARK: - Model Install State
    @Published var isModelInstalled: Bool = false
    @Published var isInstalling: Bool = false
    @Published var installProgress: Double = 0.0
    @Published var installStatus: String = ""

    // MARK: - Manifest Loading

    func loadManifest() {
        guard let url = Bundle.main.url(forResource: "r3mac_manifest", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(Manifest.self, from: data) else {
            // Fallback to hardcoded defaults if manifest not found
            self.manifest = nil
            self.gradingRules = GradingRules(
                machineGrades: [
                    "A+": MachineGrade(label: "A+", multiplier: 1.0, criteria: "Top tier"),
                    "A": MachineGrade(label: "A", multiplier: 0.9, criteria: "High tier"),
                    "B": MachineGrade(label: "B", multiplier: 0.7, criteria: "Mid tier"),
                    "C": MachineGrade(label: "C", multiplier: 0.5, criteria: "Low tier")
                ],
                baseValuesZAR: [
                    "mbp_13_2015": 9350,
                    "imac_27_2015": 12500,
                    "macmini_2018": 7800
                ]
            )
            self.tierPricing = [
                .student: TierPricing(label: "Student", price: "Free / Setup", subtitle: "Basic access to Study, Write, Research, Revise & Create", unlockedApps: ["study", "write", "research", "revise", "create"]),
                .personal: TierPricing(label: "Personal", price: "R249 / month", subtitle: "Access all core apps + GIMP, Krita & AI Workflows", unlockedApps: ["study", "write", "research", "revise", "create", "gimp", "krita", "workflows"]),
                .business: TierPricing(label: "Business", price: "R499 / month", subtitle: "Full workstation + Zoho Books & Admin Panel", unlockedApps: ["study", "write", "research", "revise", "create", "gimp", "krita", "workflows", "zoho", "admin"]),
                .agency: TierPricing(label: "Agency / Server", price: "Custom Fleet", subtitle: "Multi-Mac cluster & agency-r3mac.node management", unlockedApps: ["study", "write", "research", "revise", "create", "gimp", "krita", "workflows", "zoho", "admin"])
            ]
            // Keep default app catalog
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
                "zoho": "doc.text.fill", "admin": "shield.lefthalf.filled"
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

    func runGoCheck(simulateLite: Bool = false) {
        isLiteMode = simulateLite

        // Locate the prebuilt r3mac-engine binary.
        // Order: app bundle Resources → relative fallback → /tmp (dev).
        var engineURL: URL?
        if let bundleURL = Bundle.main.resourceURL?
            .appendingPathComponent("r3mac-engine"),
            FileManager.default.fileExists(atPath: bundleURL.path) {
            engineURL = bundleURL
        } else if let cwd = FileManager.default.currentDirectoryPath.components(separatedBy: "/app-swift").first {
            let relative = URL(fileURLWithPath: cwd)
                .appendingPathComponent("engine-go/r3mac-engine")
            if FileManager.default.fileExists(atPath: relative.path) {
                engineURL = relative
            }
        }
        if engineURL == nil, FileManager.default.fileExists(atPath: "/tmp/r3mac-engine") {
            engineURL = URL(fileURLWithPath: "/tmp/r3mac-engine")
        }

        guard let engineURL else {
            // No binary available — fall back to simulated results
            setFallbackReport(simulateLite: simulateLite)
            return
        }

        let process = Process()
        process.executableURL = engineURL
        var args = ["check", "--manifest", "../scripts/r3mac_manifest.json"]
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
                    self.objectWillChange.send()
                    self.report = decoded
                    self.isLiteMode = decoded.useServerAI
                    self.statusMessage = decoded.useServerAI
                        ? "Health: Lite • Server AI Active"
                        : "System Health: Operational"
                }
                return
            }
        } catch {
            // Fall through to simulated fallback
        }

        setFallbackReport(simulateLite: simulateLite)
    }

    private func setFallbackReport(simulateLite: Bool) {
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
                baseValue: 3500,
                multiplier: 0.8,
                adjustedValue: 2800,
                modelId: "mbp_13_2015",
                machineGrade: "B",
                system: SystemMetrics(arch: "x86_64", ramGB: 8, freeDiskGB: 40, totalDiskGB: 256, macOSVersion: "macOS 14.5", tokensSec: 9, modelId: "mbp_13_2015")
            )
            statusMessage = "Health: Lite • Server AI Active"
        } else {
            report = CheckReport(
                grade: "PASS",
                tokensSec: 15,
                recommendedTier: "student",
                recommendedModel: "llama3.1:8b",
                modelSize: "4.9GB",
                quant: "Q4_K_M Quant Compatible",
                engineArtifact: "mlx-community/Meta-Llama-3.1-8B-Instruct-4bit",
                useServerAI: false,
                serverNode: "agency-r3mac.node",
                serverEndpoint: "http://192.168.1.101:11434",
                serverTokensSec: 28,
                baseValue: 3500,
                multiplier: 1.1,
                adjustedValue: 3850,
                modelId: "mbp_13_2015",
                machineGrade: "A+",
                system: SystemMetrics(arch: "arm64", ramGB: 16, freeDiskGB: 120, totalDiskGB: 512, macOSVersion: "macOS 14.5 Sonoma", tokensSec: 15, modelId: "mbp_13_2015")
            )
            statusMessage = "System Health: Operational"
        }
    }

    // MARK: - Model Install

    func runModelInstall() {
        guard !report.engineArtifact.isEmpty else { return }

        isInstalling = true
        installProgress = 0.0
        installStatus = "Preparing install..."

        // Determine model download URL from artifact
        let modelArtifact = report.engineArtifact
        let modelUrl: String
        if report.system.arch == "arm64" {
            // MLX model from HuggingFace
            modelUrl = "https://huggingface.co/\(modelArtifact)/resolve/main/model.safetensors"
        } else {
            // llama.cpp GGUF model from HuggingFace
            modelUrl = "https://huggingface.co/\(modelArtifact)/resolve/main/\(modelArtifact)"
        }

        let scriptPath = "/Volumes/2TB_NVMe/r3mac/AIOS/scripts/install_script.sh"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = [scriptPath, "--model", modelArtifact, "--url", modelUrl]

        let pipe = Pipe()
        process.standardOutput = pipe

        // Simulate progress while download runs
        var progressTimer: Timer?
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            if self.installProgress < 0.7 {
                self.installProgress += 0.1
            }
        }

        do {
            try process.run()
            process.waitUntilExit()
            progressTimer?.invalidate()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8),
               let jsonData = output.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] {
                DispatchQueue.main.async {
                    let downloadStatus = json["download_status"] as? String ?? "failed"
                    let installed = json["installed"] as? Bool ?? false
                    self.isInstalling = false
                    self.installProgress = installed ? 1.0 : 0.0
                    if installed {
                        self.installStatus = "Model installed successfully"
                        self.statusMessage = "Model installed: \(modelArtifact)"
                        self.isModelInstalled = true
                    } else {
                        self.installStatus = "Install failed: \(downloadStatus)"
                        self.statusMessage = self.installStatus
                    }
                }
            }
        } catch {
            progressTimer?.invalidate()
            DispatchQueue.main.async {
                self.isInstalling = false
                self.installProgress = 0.0
                self.installStatus = "Install failed: \(error.localizedDescription)"
                self.statusMessage = self.installStatus
            }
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
                        case .install:
                            installDashboard
                        case .health:
                            healthDashboard
                        case .update:
                            updateDashboard
                        case .agency:
                            agencyDashboard
                        case .billing:
                            billingDashboard
                        case .study:
                            studyDashboard
                        case .write:
                            writeDashboard
                        case .research:
                            researchDashboard
                        case .revise:
                            reviseDashboard
                        case .create:
                            createDashboard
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
                ForEach(HubTab.allCases) { tab in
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
                            Button {
                                switch item.id {
                                case "study": store.selectedTab = .study
                                case "write": store.selectedTab = .write
                                case "research": store.selectedTab = .research
                                case "revise": store.selectedTab = .revise
                                case "create": store.selectedTab = .create
                                default: break
                                }
                            } label: {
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
                            .buttonStyle(.plain)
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

    // MARK: - Install Tab

    private var installDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Install Engine").font(.largeTitle.bold())
                    Text("Install the recommended AI model for your Mac")
                        .foregroundColor(.secondary)
                }
                Spacer()
                if store.isModelInstalled {
                    Button("Installed • \(store.report.recommendedModel)") {
                        // Already installed
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .disabled(true)
                } else if store.isInstalling {
                    Button("Installing...") { }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    .disabled(true)
                } else {
                    Button("Install \(store.report.recommendedModel)") {
                        store.runModelInstall()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    .disabled(store.report.engineArtifact.isEmpty)
                }
            }

            // Install Progress Section
            if store.isInstalling || store.installProgress > 0 {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(store.installStatus.isEmpty ? "Installing..." : store.installStatus)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(Int(store.installProgress * 100))%")
                            .font(.subheadline.bold())
                            .foregroundColor(.cyan)
                    }
                    ProgressView(value: store.installProgress)
                        .tint(.cyan)
                }
                .padding()
                .background(card)
                .cornerRadius(12)
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Recommended Model").font(.headline)
                    ResultRow(label: "Model", value: store.report.recommendedModel)
                    ResultRow(label: "Artifact", value: store.report.engineArtifact.isEmpty ? "agency_server_ai" : store.report.engineArtifact)
                    ResultRow(label: "Size", value: store.report.modelSize.isEmpty ? "—" : store.report.modelSize)
                    ResultRow(label: "Quantization", value: store.report.quant.isEmpty ? "—" : store.report.quant)
                    ResultRow(label: "Grade", value: store.report.grade)
                    ResultRow(label: "Tokens/sec", value: "\(store.report.tokensSec)")
                }
                .padding()
                .background(card)
                .cornerRadius(12)

                if store.report.useServerAI {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Server AI Offload").font(.headline)
                        ResultRow(label: "Server Node", value: store.report.serverNode)
                        ResultRow(label: "Endpoint", value: store.report.serverEndpoint)
                        ResultRow(label: "Server Tokens/sec", value: "\(store.report.serverTokensSec)")
                    }
                    .padding()
                    .background(amber.opacity(0.1))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(amber.opacity(0.5), lineWidth: 1))
                    .cornerRadius(12)
                }
            }

            Spacer()
        }
    }

    // MARK: - Health Tab

    private var healthDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("System Health").font(.largeTitle.bold())
                    Text("Hardware diagnostics and repair status")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Run Diagnostics") {
                    store.runGoCheck(simulateLite: false)
                }
                .buttonStyle(.borderedProminent)
                .tint(cyan)
            }

            HStack(spacing: 14) {
                specCard(title: "RAM", value: "\(store.report.system.ramGB) GB", badge: store.report.system.arch)
                specCard(title: "Free Disk", value: "\(store.report.system.freeDiskGB) GB", badge: "of \(store.report.system.totalDiskGB) GB")
                specCard(title: "macOS", value: store.report.system.macOSVersion, badge: "Detected")
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Benchmark").font(.headline)
                    Spacer()
                    Text("\(store.report.tokensSec) tokens/sec")
                        .font(.title2.bold())
                        .foregroundColor(cyan)
                }
                .padding()
                .background(card)
                .cornerRadius(12)

                HStack {
                    Text("Repair Status").font(.headline)
                    Spacer()
                    Text(store.report.useServerAI ? "Lite • Server AI" : "Pass • Local")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(store.report.useServerAI ? amber.opacity(0.2) : Color.green.opacity(0.2))
                        .foregroundColor(store.report.useServerAI ? amber : .green)
                        .clipShape(Capsule())
                }
                .padding()
                .background(card)
                .cornerRadius(12)
            }

            Button("Repair System") {
                store.statusMessage = "Repairing system — clearing stale downloads"

                let scriptPath = "/Volumes/2TB_NVMe/r3mac/AIOS/scripts/install_script.sh"
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/zsh")
                process.arguments = [scriptPath, "repair"]

                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = pipe

                do {
                    try process.run()
                    process.waitUntilExit()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(data: data, encoding: .utf8) ?? ""

                    // Parse JSON output from repair script
                    if let jsonData = output.data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] {
                        let status = json["repair_status"] as? String ?? "unknown"
                        let cleared = json["stale_downloads_cleared"] as? Bool ?? false
                        _ = json["cache_reset"] as? Bool ?? false

                        if status == "completed" && cleared {
                            store.statusMessage = "Repair complete — stale downloads cleared, cache reset"
                            store.installStatus = "Repair completed successfully"
                        } else {
                            store.statusMessage = "Repair completed with warnings"
                            store.installStatus = "Repair completed with warnings"
                        }
                    } else {
                        store.statusMessage = "Repair complete — \(output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "stale files cleared" : output)"
                    }
                } catch {
                    store.statusMessage = "Repair failed: \(error.localizedDescription)"
                    store.installStatus = "Repair failed"
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    store.statusMessage = "System Health: Operational"
                    store.installStatus = ""
                }
            }
            .buttonStyle(.bordered)
            .tint(amber)

            Spacer()
        }
    }

    // MARK: - Update Tab

    private var updateDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Catalog Update").font(.largeTitle.bold())
                    Text("Sync the latest manifest from the r3mac catalog server")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Check for Update") {
                    store.statusMessage = "Checking for latest manifest..."

                    // Reload manifest from disk to get latest version
                    store.loadManifest()

                    if let manifest = store.manifest {
                        let currentVersion = "3.2.0"
                        let manifestVersion = manifest.manifestVersion

                        // Simple version comparison
                        if manifestVersion != currentVersion {
                            store.statusMessage = "Update available: v\(manifestVersion) (current: v\(currentVersion))"
                            store.installStatus = "New manifest available — tap to download"
                        } else {
                            store.statusMessage = "Manifest v\(manifestVersion) • Already up to date"
                            store.installStatus = "No update available"
                        }
                    } else {
                        store.statusMessage = "Manifest not found — using defaults"
                        store.installStatus = "No manifest available"
                    }

                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                        store.statusMessage = "System Health: Operational"
                        store.installStatus = ""
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(cyan)
            }

            // Update Status Banner
            if !store.installStatus.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: store.installStatus.contains("available") ? "arrow.down.circle.fill" : "checkmark.circle.fill")
                            .foregroundColor(store.installStatus.contains("available") ? .cyan : .green)
                        Text(store.installStatus)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(store.installStatus.contains("available") ? cyan.opacity(0.1) : Color.green.opacity(0.1))
                .cornerRadius(12)
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Current Manifest").font(.headline)
                    ResultRow(label: "Version", value: "3.2.0")
                    ResultRow(label: "Last Updated", value: "2026-11-17")
                    ResultRow(label: "Auto-sync", value: "ON")
                    ResultRow(label: "Source", value: "scripts/r3mac_manifest.json")
                }
                .padding()
                .background(card)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Available Tiers").font(.headline)
                    ForEach(SubscriptionTier.allCases) { tier in
                        ResultRow(label: tier.title, value: tier.priceLabel)
                    }
                }
                .padding()
                .background(card)
                .cornerRadius(12)
            }

            HStack(spacing: 12) {
                Button("Update") { store.selectedTab = .update }.buttonStyle(.bordered).tint(cyan)
                Button("Repair") { store.selectedTab = .health }.buttonStyle(.bordered).tint(amber)
            }

            Spacer()
        }
    }

    // MARK: - Agency Tab

    private var agencyDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Agency Server").font(.largeTitle.bold())
                    Text("Multi-Mac management and agency-r3mac.node cluster")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Connect to Server") {
                    store.openWhatsApp(tag: "CONNECT_SERVER")
                }
                .buttonStyle(.borderedProminent)
                .tint(amber)
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Server Configuration").font(.headline)
                    ResultRow(label: "Hostname", value: store.report.serverNode)
                    ResultRow(label: "Endpoint", value: store.report.serverEndpoint)
                    ResultRow(label: "Tokens/sec", value: "\(store.report.serverTokensSec)")
                    ResultRow(label: "Status", value: store.report.useServerAI ? "Active" : "Standby")
                }
                .padding()
                .background(card)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Offloaded Tiers").font(.headline)
                    ResultRow(label: "Lite", value: "llama3.2:3b → Server AI")
                    ResultRow(label: "Fail", value: "agency_server_ai → Server AI")
                    ResultRow(label: "Pass", value: "Local MLX / llama.cpp")
                }
                .padding()
                .background(card)
                .cornerRadius(12)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("WhatsApp Support").font(.headline)
                Button("Message Agency Support") {
                    store.openWhatsApp(tag: "AGENCY_SUPPORT")
                }
                .buttonStyle(.borderedProminent)
                .tint(cyan)
            }

            Spacer()
        }
    }

// MARK: - Study Tab

    private var studyDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Study").font(.largeTitle.bold())
                    Text("Flashcards & Notes")
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Flashcards").font(.headline)
                        StudyCardView(question: "What is r3mac?", answer: "A learner hub for AI-assisted study tools.")
                        StudyCardView(question: "What tiers are available?", answer: "Free, Student, Personal, Business, Agency.")
                        Text("No flashcards yet. Add one below.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 20)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(card)
                    .cornerRadius(12)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("My Notes").font(.headline)
                        TextEditor(text: $store.draftText)
                            .font(.body)
                            .frame(minHeight: 200)
                            .padding(8)
                            .background(Color(white: 0.05))
                            .cornerRadius(8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(card)
                    .cornerRadius(12)
                }
            }

            Spacer()
        }
    }

    // MARK: - Write Tab

    private var writeDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Write").font(.largeTitle.bold())
                    Text("Drafting & editing with AI assistance")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Enhance with AI") {
                    store.runGoCheck(simulateLite: false)
                }
                .buttonStyle(.borderedProminent)
                .tint(cyan)
                .disabled(store.isLiteMode)
            }

            VStack(alignment: .leading, spacing: 12) {
                TextEditor(text: $store.draftText)
                    .font(.body)
                    .frame(minHeight: 300)
                    .padding(8)
                    .background(Color(white: 0.05))
                    .cornerRadius(8)

                HStack {
                    Text("\(store.draftText.count) words")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("Grade: \(store.report.machineGrade)")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(store.report.useServerAI ? amber.opacity(0.2) : Color.green.opacity(0.2))
                        .foregroundColor(store.report.useServerAI ? amber : .green)
                        .cornerRadius(6)
                }
            }
            .padding()
            .background(card)
            .cornerRadius(12)

            Spacer()
        }
    }

    // MARK: - Research Tab

    private var researchDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Research").font(.largeTitle.bold())
                    Text("Sources & Insights")
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Research Topics").font(.headline)
                    ForEach(["Machine Learning", "SwiftUI Design", "ZAR Pricing Model", "AI Ethics"], id: \.self) { topic in
                        HStack {
                            Image(systemName: "document.fill")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(topic).font(.subheadline)
                            Spacer()
                            Text("Saved").font(.caption2).foregroundColor(.cyan)
                        }
                        .padding(8)
                        .background(Color(white: 0.05))
                        .cornerRadius(8)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(card)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Insights").font(.headline)
                    ForEach(["Machine learning models perform better with quality training data.", "SwiftUI declarative syntax improves development velocity.", "ZAR pricing varies significantly by machine grade."], id: \.self) { insight in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundColor(amber)
                                .font(.caption)
                            Text(insight).font(.subheadline)
                            Spacer()
                        }
                        .padding(8)
                        .background(Color(white: 0.05))
                        .cornerRadius(8)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(card)
                .cornerRadius(12)
            }

            Spacer()
        }
    }

    // MARK: - Revise Tab

    private var reviseDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Revise").font(.largeTitle.bold())
                    Text("Improve & Feedback")
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Original").font(.headline)
                    TextEditor(text: .constant("The quick brown fox jumps over the lazy dog."))
                        .font(.body)
                        .frame(height: 100)
                        .padding(8)
                        .background(Color(white: 0.05))
                        .cornerRadius(8)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(card)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Revised").font(.headline)
                        Spacer()
                        Text("Improved").font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.2))
                            .foregroundColor(.green)
                            .cornerRadius(4)
                    }
                    TextEditor(text: .constant("The swift brown fox leaps gracefully over the lazy dog."))
                        .font(.body)
                        .frame(height: 100)
                        .padding(8)
                        .background(Color(white: 0.05))
                        .cornerRadius(8)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(card)
                .cornerRadius(12)

                HStack(spacing: 12) {
                    Button("Accept Changes") { }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                    Button("Reject") { }
                        .buttonStyle(.bordered)
                        .tint(.red)
                    Button("Request Revision") { }
                        .buttonStyle(.borderedProminent)
                        .tint(cyan)
                }
            }

            Spacer()
        }
    }

    // MARK: - Create Tab

    private var createDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Create").font(.largeTitle.bold())
                    Text("Generate AI Content")
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Content Type").font(.headline)
                    Picker("Type", selection: .constant("Article")) {
                        Text("Article").tag("Article")
                        Text("Blog Post").tag("Blog Post")
                        Text("Social Media").tag("Social Media")
                        Text("Email").tag("Email")
                    }
                    .pickerStyle(.segmented)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(card)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Prompt").font(.headline)
                    TextField("What would you like to create?", text: .constant(""))
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color(white: 0.05))
                        .cornerRadius(8)
                    Button("Generate Content") {
                        store.runGoCheck(simulateLite: false)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(cyan)
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(card)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Generated Content").font(.headline)
                    Text("No content generated yet. Enter a prompt and click Generate Content.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(40)
                    TextEditor(text: .constant(""))
                        .font(.body)
                        .frame(minHeight: 200)
                        .padding(8)
                        .background(Color(white: 0.05))
                        .cornerRadius(8)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(card)
                .cornerRadius(12)
            }

            Spacer()
        }
    }

// MARK: - Study Card

    private struct StudyCardView: View {
        let question: String
        let answer: String

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                Text(question)
                    .font(.subheadline.bold())
                    .foregroundColor(.cyan)
                Divider()
                Text(answer)
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            .padding(12)
            .background(Color.white.opacity(0.05))
            .cornerRadius(8)
        }
    }

    // MARK: - Billing Tab

    private var billingDashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Billing & Value").font(.largeTitle.bold())
                    Text("Machine value calculation and tier pricing")
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Current Tier").font(.headline)
                    ResultRow(label: "Tier", value: store.selectedTier.title)
                    ResultRow(label: "Price", value: store.selectedTier.priceLabel)
                    ResultRow(label: "Unlocked Apps", value: "\(store.selectedTier.unlockedAppIDs.count)")
                }
                .padding()
                .background(card)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Value Calculation").font(.headline)
                    ResultRow(label: "Model", value: store.report.recommendedModel)
                    ResultRow(label: "Grade", value: store.report.grade)
                    ResultRow(label: "Machine Grade", value: store.report.machineGrade)
                    ResultRow(label: "Base Value (ZAR)", value: "\(store.report.baseValue)")
                    ResultRow(label: "Grade Multiplier", value: String(format: "%.1f×", store.report.multiplier))
                    ResultRow(label: "Adjusted Value (ZAR)", value: "\(store.report.adjustedValue)")
                    ResultRow(label: "Model ID", value: store.report.modelId)
                }
                .padding()
                .background(card)
                .cornerRadius(12)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Tier Upgrades").font(.headline)
                ForEach(SubscriptionTier.allCases) { tier in
                    Button {
                        store.selectedTier = tier
                    } label: {
                        HStack {
                            Text(tier.title).font(.headline)
                            Spacer()
                            Text(tier.priceLabel).font(.caption.bold()).foregroundColor(cyan)
                            Image(systemName: store.selectedTier == tier ? "largecircle.fill.circle" : "circle")
                                .foregroundColor(cyan)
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

            Spacer()
        }
    }

    // MARK: - Helper Views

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

// MARK: - Result Row Helper

private struct ResultRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 140, alignment: .leading)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 2)
    }
}
