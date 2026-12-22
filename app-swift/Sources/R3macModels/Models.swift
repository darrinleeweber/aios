// Swift mirror of engine-go/main.go's Manifest struct.
// Kept in sync with schemas in engine-go/main.go and scripts/r3mac_manifest.json.
// This module contains pure Foundation/Codable types with no SwiftUI dependencies,
// allowing it to be imported by unit tests without SwiftUI linking issues.

import Foundation
import SwiftUI

public struct Manifest: Codable {
    public let manifestVersion: String
    public let manifestId: String?
    public let lastUpdated: String
    public let updated: String?
    public let updatedBy: String?
    public let minAppVersion: String?
    public let forceUpdateBelow: String?
    public let whatsappContact: String
    public let agencyNode: AgencyNode
    public let gradingRules: GradingRules
    public let models: [String: ModelSpec]
    public let healthRules: [String: HealthRule]?
    public let repairActions: [RepairAction]?
    public let mcpServers: [String: MCPServer]?
    public let agentSkills: [String: [String: String]]?
    public let apps: [AppSpec]
    public let tiers: [String: TierSpec]

    enum CodingKeys: String, CodingKey {
        case manifestVersion = "manifest_version"
        case manifestId = "manifest_id"
        case lastUpdated = "last_updated"
        case updated
        case updatedBy = "updated_by"
        case minAppVersion = "min_app_version"
        case forceUpdateBelow = "force_update_below"
        case whatsappContact = "whatsapp_contact"
        case agencyNode = "agency_node"
        case gradingRules = "grading_rules"
        case models
        case healthRules = "health_rules"
        case repairActions = "repair_actions"
        case mcpServers = "mcp_servers"
        case agentSkills = "agent_skills"
        case apps
        case tiers
    }
}

public struct HealthRule: Codable {
    public let minRamGB: Int?
    public let minDiskFreeGB: Int?
    public let minTokensPerSec: Int?
    public let defaultModel: String?
    public let action: String?
    public let fallback: String?

    enum CodingKeys: String, CodingKey {
        case minRamGB = "min_ram_gb"
        case minDiskFreeGB = "min_disk_free_gb"
        case minTokensPerSec = "min_tokens_per_sec"
        case defaultModel = "default_model"
        case action
        case fallback
    }
}

public struct RepairAction: Codable, Identifiable {
    public let id: String
    public let issue: String
    public let label: String
    public let fix: String

    public init(issue: String, label: String, fix: String) {
        self.id = issue
        self.issue = issue
        self.label = label
        self.fix = fix
    }
}

public struct MCPServer: Codable, Identifiable {
    public let id: String
    public let name: String
    public let package: String
    public let description: String
    public let tools: [String]

    enum CodingKeys: String, CodingKey {
        case name, package, description, tools
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try c.decode(String.self, forKey: .name)
        self.package = try c.decode(String.self, forKey: .package)
        self.description = try c.decode(String.self, forKey: .description)
        self.tools = try c.decode([String].self, forKey: .tools)
        self.id = self.package
    }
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
    public let priceType: String?
    public let recommended: Bool
    public let description: String
    public let tilesUnlocked: [String]
    public let tilesLocked: [String]?
    public let apps: [String]?
    public let models: [String]?
    public let mcps: [String]?
    public let skills: [String]?
    public let maxMacs: Int?
    public let upgradePath: String

    enum CodingKeys: String, CodingKey {
        case label, badge, recommended, description, apps, models, mcps, skills
        case priceLabel = "price_label"
        case priceType = "price_type"
        case tilesUnlocked = "tiles_unlocked"
        case tilesLocked = "tiles_locked"
        case maxMacs = "max_macs"
        case upgradePath = "upgrade_path"
    }

    public init(label: String, badge: String, priceLabel: String, priceType: String? = nil, recommended: Bool, description: String, tilesUnlocked: [String], tilesLocked: [String]? = nil, apps: [String]? = nil, models: [String]? = nil, mcps: [String]? = nil, skills: [String]? = nil, maxMacs: Int? = nil, upgradePath: String) {
        self.label = label
        self.badge = badge
        self.priceLabel = priceLabel
        self.priceType = priceType
        self.recommended = recommended
        self.description = description
        self.tilesUnlocked = tilesUnlocked
        self.tilesLocked = tilesLocked
        self.apps = apps
        self.models = models
        self.mcps = mcps
        self.skills = skills
        self.maxMacs = maxMacs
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

    /// All tile IDs in the canonical v3.2.0 manifest (12 apps).
    public static let allTileIDs: Set<String> = [
        "study", "write", "research", "revise", "create",
        "gimp", "krita", "workflows",
        "zoho", "invoices", "clients", "admin"
    ]

    /// Fallback entitlements matching scripts/r3mac_manifest.json when no
    /// decoded manifest is available. Prefer `unlockedAppIDs(from:)` when a
    /// Manifest is loaded so tier entitlements stay manifest-driven.
    public var unlockedAppIDs: Set<String> {
        defaultUnlockedAppIDs(from: nil)
    }

    /// Derive unlocked tile IDs from the canonical manifest's
    /// `tiers[tier].tiles_unlocked` field, falling back to manifest-aligned
    /// defaults if no manifest is provided.
    public func unlockedAppIDs(from manifest: Manifest?) -> Set<String> {
        if let spec = manifest?.tiers[rawValue]?.tilesUnlocked {
            return Set(spec)
        }
        return defaultUnlockedAppIDs(from: manifest)
    }

    private func defaultUnlockedAppIDs(from manifest: Manifest?) -> Set<String> {
        switch self {
        case .student:
            return ["study", "write", "research", "revise", "create"]
        case .personal:
            return ["study", "write", "research", "revise", "create", "gimp", "krita", "workflows"]
        case .business, .agency:
            return Self.allTileIDs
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

// MARK: - Entitlement & ServerAI (Control Plane Integration)

public struct Entitlement: Codable {
    public let enabled: Bool
    public let queuePriority: Int
    public let monthlyTokenLimit: Int
    public let priceLabels: [String: String]

    public init(enabled: Bool, queuePriority: Int, monthlyTokenLimit: Int, priceLabels: [String: String]) {
        self.enabled = enabled
        self.queuePriority = queuePriority
        self.monthlyTokenLimit = monthlyTokenLimit
        self.priceLabels = priceLabels
    }

    enum CodingKeys: String, CodingKey {
        case enabled
        case queuePriority = "queue_priority"
        case monthlyTokenLimit = "monthly_token_limit"
        case priceLabels = "price_labels"
    }
}

public struct ServerAI: Codable {
    public let enabled: Bool
    public let endpoint: String
    public let modelId: String

    public init(enabled: Bool, endpoint: String, modelId: String) {
        self.enabled = enabled
        self.endpoint = endpoint
        self.modelId = modelId
    }

    enum CodingKeys: String, CodingKey {
        case enabled
        case endpoint
        case modelId = "model_id"
    }
}

// MARK: - Study Models (StudyStore)

/// Type of study session activity.
public enum SessionType: String, Codable, CaseIterable {
    case flashcard = "flashcard"
    case note = "note"
    case lesson = "lesson"
}

/// A flashcard with SM-2 spaced repetition scheduling.
public struct Flashcard: Codable, Equatable, Identifiable {
    public let id: UUID
    public var question: String
    public var answer: String
    public var tags: [String]
    public var folderId: UUID?
    public var interval: Int
    public var repetitions: Int
    public var easeFactor: Double
    public var dueDate: Date
    public var lastReviewed: Date?

    public init(id: UUID = UUID(), question: String, answer: String, tags: [String] = [], folderId: UUID? = nil,
                easeFactor: Double = 2.5, interval: Int = 0, repetitions: Int = 0,
                dueDate: Date = Date(), lastReviewed: Date? = nil) {
        self.id = id
        self.question = question
        self.answer = answer
        self.tags = tags
        self.folderId = folderId
        self.easeFactor = easeFactor
        self.interval = interval
        self.repetitions = repetitions
        self.dueDate = dueDate
        self.lastReviewed = lastReviewed
    }

    /// Whether this card is due for review.
    public var isDue: Bool {
        dueDate <= Date()
    }

    /// Apply SM-2 review with quality 0-5.
    public mutating func review(quality: Int) {
        lastReviewed = Date()
        if quality >= 3 {
            repetitions += 1
            if repetitions == 1 {
                interval = 1
            } else if repetitions == 2 {
                interval = 6
            } else {
                interval = Int(Double(interval) * easeFactor)
            }
        } else {
            repetitions = 0
            interval = 1
        }
        if easeFactor < 1.3 { easeFactor = 1.3 }
        let qDiff = Double(5 - quality)
        easeFactor += (0.1 - qDiff * (0.08 + qDiff * 0.02))
        if easeFactor < 1.3 { easeFactor = 1.3 }
        dueDate = Calendar.current.date(byAdding: .day, value: interval, to: Date()) ?? Date()
    }
}

/// A study note with bidirectional linking.
public struct StudyNote: Codable, Equatable {
    public let id: UUID
    public var title: String
    public var content: String
    public var tags: [String]
    public var folderId: UUID?
    public var linkedNoteIds: [UUID]

    public init(id: UUID = UUID(), title: String, content: String = "", tags: [String] = [],
                folderId: UUID? = nil, linkedNoteIds: [UUID] = []) {
        self.id = id
        self.title = title
        self.content = content
        self.tags = tags
        self.folderId = folderId
        self.linkedNoteIds = linkedNoteIds
    }
}

/// A topic within a lesson module.
public struct StudyTopic: Codable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public var isCompleted: Bool

    public init(id: UUID = UUID(), title: String, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}

/// A module within a study lesson.
public struct StudyModule: Codable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public var topics: [StudyTopic]

    public init(id: UUID = UUID(), title: String, topics: [StudyTopic] = []) {
        self.id = id
        self.title = title
        self.topics = topics
    }
}

/// A study lesson containing modules and topics.
public struct StudyLesson: Codable, Equatable {
    public let id: UUID
    public var title: String
    public var lessonDescription: String
    public var modules: [StudyModule]
    public var tags: [String]
    public var isCompleted: Bool

    public init(id: UUID = UUID(), title: String, lessonDescription: String = "", modules: [StudyModule] = [],
                tags: [String] = [], isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.lessonDescription = lessonDescription
        self.modules = modules
        self.tags = tags
        self.isCompleted = isCompleted
    }
}

/// A study folder for organizing notes and flashcards.
public struct StudyFolder: Codable, Equatable, Identifiable {
    public let id: UUID
    public var name: String
    public var parentId: UUID?
    public var color: String

    public init(id: UUID = UUID(), name: String, parentId: UUID? = nil, color: String = "#00F0FF") {
        self.id = id
        self.name = name
        self.parentId = parentId
        self.color = color
    }
}

/// A study session record.
public struct StudySession: Codable, Equatable, Identifiable {
    public let id: UUID
    public var type: SessionType
    public var durationMinutes: Int
    public var cardsReviewed: Int
    public var cardsCorrect: Int
    public var notesCreated: Int
    public var notesEdited: Int
    public var completedAt: Date

    public init(id: UUID = UUID(), type: SessionType, durationMinutes: Int, cardsReviewed: Int = 0,
                cardsCorrect: Int = 0, notesCreated: Int = 0, notesEdited: Int = 0,
                completedAt: Date = Date()) {
        self.id = id
        self.type = type
        self.durationMinutes = durationMinutes
        self.cardsReviewed = cardsReviewed
        self.cardsCorrect = cardsCorrect
        self.notesCreated = notesCreated
        self.notesEdited = notesEdited
        self.completedAt = completedAt
    }
}

// MARK: - Research Models (ResearchStore)

/// A research source (URL, document, etc.).
public struct ResearchSource: Codable, Equatable, Identifiable {
    /// Source type for research materials.
    public enum SourceType: String, Codable, CaseIterable {
        case web = "web"
        case document = "document"
        case video = "video"
    }

    public let id: UUID
    public var title: String
    public var url: String
    public var type: SourceType
    public var summary: String
    public var tags: [String]

    public init(id: UUID = UUID(), title: String, url: String, type: SourceType = .web,
                summary: String = "", tags: [String] = []) {
        self.id = id
        self.title = title
        self.url = url
        self.type = type
        self.summary = summary
        self.tags = tags
    }
}

/// An AI-generated insight from research sources.
public struct ResearchInsight: Codable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public var content: String
    public var sourceIds: [UUID]
    public var confidence: Double

    public init(id: UUID = UUID(), title: String, content: String, sourceIds: [UUID] = [],
                confidence: Double = 0.0) {
        self.id = id
        self.title = title
        self.content = content
        self.sourceIds = sourceIds
        self.confidence = confidence
    }
}

// MARK: - Revision Models (Revise tab)

/// A saved revision of text with before/after state for version history.
public struct Revision: Codable, Equatable, Identifiable {
    public let id: UUID
    public let original: String
    public let revised: String
    public let createdAt: Date
    public var isAccepted: Bool

    public init(id: UUID = UUID(), original: String, revised: String,
                createdAt: Date = Date(), isAccepted: Bool = false) {
        self.id = id
        self.original = original
        self.revised = revised
        self.createdAt = createdAt
        self.isAccepted = isAccepted
    }
}

// MARK: - Generated Content Model (Create tab)

/// A piece of AI-generated content with metadata for export.
public struct GeneratedContent: Codable, Equatable, Identifiable {
    public let id: UUID
    public let prompt: String
    public let contentType: String
    public let text: String
    public let createdAt: Date

    public init(id: UUID = UUID(), prompt: String, contentType: String,
                text: String, createdAt: Date = Date()) {
        self.id = id
        self.prompt = prompt
        self.contentType = contentType
        self.text = text
        self.createdAt = createdAt
    }
}
