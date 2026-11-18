// Swift mirror of engine-go/main.go's Manifest struct.
// Kept in sync with schemas in engine-go/main.go and scripts/r3mac_manifest.json.
// This module contains pure Foundation/Codable types with no SwiftUI dependencies,
// allowing it to be imported by unit tests without SwiftUI linking issues.

import Foundation
import SwiftUI

public struct Manifest: Codable {
    public let manifestVersion: String
    public let lastUpdated: String
    public let whatsappContact: String
    public let agencyNode: AgencyNode
    public let gradingRules: GradingRules
    public let models: [String: ModelSpec]
    public let apps: [AppSpec]
    public let tiers: [String: TierSpec]
}

public struct AgencyNode: Codable {
    public let hostname: String
    public let endpoint: String
    public let serverTokensSec: Int
}

public struct GradingRules: Codable {
    public let machineGrades: [String: MachineGrade]
    public let baseValuesZAR: [String: Int]

    public init(machineGrades: [String: MachineGrade], baseValuesZAR: [String: Int]) {
        self.machineGrades = machineGrades
        self.baseValuesZAR = baseValuesZAR
    }
}

public struct MachineGrade: Codable {
    public let label: String
    public let multiplier: Float
    public let criteria: String

    public init(label: String, multiplier: Float, criteria: String) {
        self.label = label
        self.multiplier = multiplier
        self.criteria = criteria
    }
}

public struct ModelSpec: Codable {
    public let id: String
    public let displaySize: String
    public let quant: String
    public let minRAMGB: Int
    public let minFreeDiskGB: Int
    public let minTokensSec: Int
    public let recommendedTier: String
    public let offloadNode: String
    public let endpoint: String
    public let engineMap: [String: String]

    public init(id: String, displaySize: String, quant: String, minRAMGB: Int, minFreeDiskGB: Int, minTokensSec: Int, recommendedTier: String, offloadNode: String, endpoint: String, engineMap: [String: String]) {
        self.id = id
        self.displaySize = displaySize
        self.quant = quant
        self.minRAMGB = minRAMGB
        self.minFreeDiskGB = minFreeDiskGB
        self.minTokensSec = minTokensSec
        self.recommendedTier = recommendedTier
        self.offloadNode = offloadNode
        self.endpoint = endpoint
        self.engineMap = engineMap
    }
}

public struct AppSpec: Codable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let businessSubtitle: String
    public let icon: String
    public let minTier: String

    public init(id: String, name: String, subtitle: String, businessSubtitle: String, icon: String, minTier: String) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.businessSubtitle = businessSubtitle
        self.icon = icon
        self.minTier = minTier
    }
}

public struct TierSpec: Codable {
    public let label: String
    public let badge: String
    public let priceLabel: String
    public let recommended: Bool
    public let description: String
    public let tilesUnlocked: [String]
    public let upgradePath: String

    public init(label: String, badge: String, priceLabel: String, recommended: Bool, description: String, tilesUnlocked: [String], upgradePath: String) {
        self.label = label
        self.badge = badge
        self.priceLabel = priceLabel
        self.recommended = recommended
        self.description = description
        self.tilesUnlocked = tilesUnlocked
        self.upgradePath = upgradePath
    }
}

// Helper to look up a tier by its string key from the manifest.
public func tier(forKey key: String, from manifest: Manifest) -> SubscriptionTier? {
    switch key {
    case "student": return .student
    case "personal": return .personal
    case "business": return .business
    case "agency": return .agency
    default: return nil
    }
}

// Helper to look up a machine grade by label.
public func machineGrade(forLabel label: String, from manifest: Manifest) -> MachineGrade? {
    manifest.gradingRules.machineGrades[label]
}

// Helper to look up base ZAR value for a model key.
public func baseValueZAR(forModelKey key: String, from manifest: Manifest) -> Int {
    manifest.gradingRules.baseValuesZAR[key] ?? 9350 // fallback to A+ base
}

public enum HubTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case check = "Check"
    case install = "Install"
    case health = "Health"
    case update = "Update"
    case agency = "Agency"
    case billing = "Billing"
    case study = "Study"
    case write = "Write"
    case research = "Research"
    case revise = "Revise"
    case create = "Create"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .check: return "checkmark.shield.fill"
        case .install: return "arrow.down.circle.fill"
        case .health: return "waveform.path.ecg"
        case .update: return "arrow.triangle.2.circlepath"
        case .agency: return "server.rack"
        case .billing: return "creditcard.fill"
        case .study: return "book.fill"
        case .write: return "square.and.pencil"
        case .research: return "magnifyingglass"
        case .revise: return "arrow.triangle.2.circlepath"
        case .create: return "sparkles"
        }
    }
}

public enum SubscriptionTier: String, CaseIterable, Identifiable, Codable {
    case student
    case personal
    case business
    case agency

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .student: return "Student"
        case .personal: return "Personal"
        case .business: return "Business"
        case .agency: return "Agency / Server"
        }
    }

    public var priceLabel: String {
        switch self {
        case .student: return "Free / Setup"
        case .personal: return "R249 / month"
        case .business: return "R499 / month"
        case .agency: return "Custom Fleet"
        }
    }

    public var subtitle: String {
        switch self {
        case .student: return "Basic access to Study, Write, Research, Revise & Create"
        case .personal: return "Access all core apps + GIMP, Krita & AI Workflows"
        case .business: return "Full workstation + Zoho Books, Admin Panel & Proxmox"
        case .agency: return "Multi-Mac management & agency-r3mac.node cluster"
        }
    }

    public var unlockedAppIDs: Set<String> {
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

public struct LearnerAppTile: Identifiable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let businessSubtitle: String
    public let symbol: String
    public let minTier: SubscriptionTier

    public init(id: String, name: String, subtitle: String, businessSubtitle: String, symbol: String, minTier: SubscriptionTier) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.businessSubtitle = businessSubtitle
        self.symbol = symbol
        self.minTier = minTier
    }

    public static let catalog: [LearnerAppTile] = [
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

public struct CheckReport: Codable {
    public let grade: String
    public let tokensSec: Int
    public let recommendedTier: String
    public let recommendedModel: String
    public let modelSize: String
    public let quant: String
    public let engineArtifact: String
    public let useServerAI: Bool
    public let serverNode: String
    public let serverEndpoint: String
    public let serverTokensSec: Int
    public let baseValue: Int
    public let multiplier: Float
    public let adjustedValue: Int
    public let modelId: String
    public let machineGrade: String
    public let system: SystemMetrics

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

    public init(grade: String, tokensSec: Int, recommendedTier: String, recommendedModel: String, modelSize: String, quant: String, engineArtifact: String, useServerAI: Bool, serverNode: String, serverEndpoint: String, serverTokensSec: Int, baseValue: Int, multiplier: Float, adjustedValue: Int, modelId: String, machineGrade: String, system: SystemMetrics) {
        self.grade = grade
        self.tokensSec = tokensSec
        self.recommendedTier = recommendedTier
        self.recommendedModel = recommendedModel
        self.modelSize = modelSize
        self.quant = quant
        self.engineArtifact = engineArtifact
        self.useServerAI = useServerAI
        self.serverNode = serverNode
        self.serverEndpoint = serverEndpoint
        self.serverTokensSec = serverTokensSec
        self.baseValue = baseValue
        self.multiplier = multiplier
        self.adjustedValue = adjustedValue
        self.modelId = modelId
        self.machineGrade = machineGrade
        self.system = system
    }

    public static let defaultPass = CheckReport(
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
        system: .init(arch: "arm64", ramGB: 16, freeDiskGB: 120, totalDiskGB: 512, macOSVersion: "macOS 14.5 Sonoma", tokensSec: 15, modelId: "mbp_13_2015")
    )
}

public struct SystemMetrics: Codable {
    public let arch: String
    public let ramGB: Int
    public let freeDiskGB: Int
    public let totalDiskGB: Int
    public let macOSVersion: String
    public let tokensSec: Int
    public let modelId: String

    enum CodingKeys: String, CodingKey {
        case arch
        case ramGB = "ram_gb"
        case freeDiskGB = "free_disk_gb"
        case totalDiskGB = "total_disk_gb"
        case macOSVersion = "macos_version"
        case tokensSec = "tokens_sec"
        case modelId = "model_id"
    }

    public init(arch: String, ramGB: Int, freeDiskGB: Int, totalDiskGB: Int, macOSVersion: String, tokensSec: Int, modelId: String) {
        self.arch = arch
        self.ramGB = ramGB
        self.freeDiskGB = freeDiskGB
        self.totalDiskGB = totalDiskGB
        self.macOSVersion = macOSVersion
        self.tokensSec = tokensSec
        self.modelId = modelId
    }
}
