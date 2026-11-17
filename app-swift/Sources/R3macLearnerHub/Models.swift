import Foundation

enum HubTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case check = "Check"
    case install = "Install"
    case health = "Health"
    case update = "Update"
    case agency = "Agency"
    case billing = "Billing"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .check: return "checkmark.shield.fill"
        case .install: return "arrow.down.circle.fill"
        case .health: return "waveform.path.ecg"
        case .update: return "arrow.triangle.2.circlepath"
        case .agency: return "server.rack"
        case .billing: return "creditcard.fill"
        }
    }
}

enum SubscriptionTier: String, CaseIterable, Identifiable, Codable {
    case student
    case personal
    case business
    case agency

    var id: String { rawValue }

    var title: String {
        switch self {
        case .student: return "Student"
        case .personal: return "Personal"
        case .business: return "Business"
        case .agency: return "Agency / Server"
        }
    }

    var priceLabel: String {
        switch self {
        case .student: return "Free / Setup"
        case .personal: return "R249 / month"
        case .business: return "R499 / month"
        case .agency: return "Custom Fleet"
        }
    }

    var subtitle: String {
        switch self {
        case .student: return "Basic access to Study, Write, Research, Revise & Create"
        case .personal: return "Access all core apps + GIMP, Krita & AI Workflows"
        case .business: return "Full workstation + Zoho Books, Admin Panel & Proxmox"
        case .agency: return "Multi-Mac management & agency-r3mac.node cluster"
        }
    }

    var unlockedAppIDs: Set<String> {
        switch self {
        case .student:
            return ["study", "write", "research", "revise", "create"]
        case .personal:
            return ["study", "write", "research", "revise", "create", "gimp", "krita", "workflows"]
        case .business, .agency:
            return ["study", "write", "research", "revise", "create", "gimp", "krita", "workflows", "zoho", "admin"]
        }
    }
}

struct LearnerAppTile: Identifiable {
    let id: String
    let name: String
    let subtitle: String
    let businessSubtitle: String
    let symbol: String
    let minTier: SubscriptionTier

    static let catalog: [LearnerAppTile] = [
        .init(id: "study", name: "Study", subtitle: "Flashcards & Notes", businessSubtitle: "Learning modules", symbol: "book.fill", minTier: .student),
        .init(id: "write", name: "Write", subtitle: "Drafting & editing", businessSubtitle: "Editor & Notes", symbol: "square.and.pencil", minTier: .student),
        .init(id: "research", name: "Research", subtitle: "Sources & Insights", businessSubtitle: "Knowledge lookup", symbol: "magnifyingglass", minTier: .student),
        .init(id: "revise", name: "Revise", subtitle: "Improve & Feedback", businessSubtitle: "Review & edit", symbol: "arrow.triangle.2.circlepath", minTier: .student),
        .init(id: "create", name: "Create", subtitle: "Generate Content", businessSubtitle: "Content generator", symbol: "sparkles", minTier: .student),
        .init(id: "gimp", name: "GIMP", subtitle: "Image Editor", businessSubtitle: "Image editor", symbol: "photo.on.rectangle", minTier: .personal),
        .init(id: "krita", name: "Krita", subtitle: "Digital Painting", businessSubtitle: "Digital painting", symbol: "paintbrush.pointed.fill", minTier: .personal),
        .init(id: "workflows", name: "AI Workflows", subtitle: "Advanced AI Pipelines", businessSubtitle: "Automations & pipelines", symbol: "point.3.connected.trianglepath.dotted", minTier: .personal),
        .init(id: "zoho", name: "Zoho Books", subtitle: "Finance & invoices", businessSubtitle: "Finance & invoices", symbol: "doc.text.fill", minTier: .business),
        .init(id: "admin", name: "Admin Panel", subtitle: "Users, roles & permissions", businessSubtitle: "Users, roles & permissions", symbol: "shield.lefthalf.filled", minTier: .business)
    ]
}

struct CheckReport: Codable {
    let grade: String
    let tokensSec: Int
    let recommendedTier: String
    let recommendedModel: String
    let modelSize: String
    let quant: String
    let engineArtifact: String
    let useServerAI: Bool
    let serverNode: String
    let serverEndpoint: String
    let serverTokensSec: Int
    let baseValue: Int
    let multiplier: Float
    let adjustedValue: Int
    let modelId: String
    let machineGrade: String
    let system: SystemMetrics

    enum CodingKeys: String, CodingKey {
        case grade
        case tokensSec = "tokens_sec"
        case recommendedTier = "recommended_tier"
        case recommendedModel = "recommended_model"
        case modelSize = "model_size"
        case quant
        case engineArtifact = "engine_artifact"
        case useServerAI = "use_server_ai"
        case serverNode = "server_node"
        case serverEndpoint = "server_endpoint"
        case serverTokensSec = "server_tokens_sec"
        case baseValue = "base_value_zar"
        case multiplier = "multiplier"
        case adjustedValue = "adjusted_value_zar"
        case modelId = "model_id"
        case machineGrade = "machine_grade"
        case system
    }

    static let defaultPass = CheckReport(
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
        baseValue: 9350,
        multiplier: 1.0,
        adjustedValue: 9350,
        modelId: "mbp_13_2015",
        machineGrade: "A+",
        system: .init(arch: "arm64", ramGB: 16, freeDiskGB: 120, totalDiskGB: 512, macOSVersion: "macOS 14.5 Sonoma", tokensSec: 15, modelId: "mbp_13_2015")
    )
}

struct SystemMetrics: Codable {
    let arch: String
    let ramGB: Int
    let freeDiskGB: Int
    let totalDiskGB: Int
    let macOSVersion: String
    let tokensSec: Int
    let modelId: String

    enum CodingKeys: String, CodingKey {
        case arch
        case ramGB = "ram_gb"
        case freeDiskGB = "free_disk_gb"
        case totalDiskGB = "total_disk_gb"
        case macOSVersion = "macos_version"
        case tokensSec = "tokens_sec"
        case modelId = "model_id"
    }
}
