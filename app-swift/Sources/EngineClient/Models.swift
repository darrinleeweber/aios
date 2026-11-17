import Foundation

/// Codable mirror of the Go `GradeResult` JSON output from `engine-go`.
/// Codable mirror of the Go `GradeResult` JSON output from `engine-go`.
public struct GradeResult: Codable, Sendable {
    public let manifestVersion: String
    public let machineGrade: String   // "A+" | "A" | "B" | "C"
    public let machineLabel: String
    public let multiplier: Double
    public let modelId: String
    public let baseValue: Int
    public let adjustedValue: Int     // BaseValue * Multiplier, rounded
    public let engineTier: String     // "pass" | "lite" | "fail"
    public let engineModel: String?   // resolved local model (empty when fallback)
    public let fallbackEndpoint: String? // set when tier == fail
    public let tilesUnlocked: [String]?
}

/// Codable mirror of the Go `MachineSpec` input.
public struct MachineSpec: Encodable, Sendable {
    public let modelID: String
    public let os: String             // "native_sequoia", "oclp_sequoia", "other"
    public let ssdHealthPct: Int      // 0-100
    public let cosmeticWear: String   // "none", "minor", "major"
    public let batteryCycles: Int
    public let needsRepair: Bool
    public let functional: Bool
    public let ramGB: Int
    public let tokensSec: Double
    public let arch: String           // "arm64" or "x86_64"

    public init(
        modelID: String,
        os: String,
        ssdHealthPct: Int,
        cosmeticWear: String,
        batteryCycles: Int,
        needsRepair: Bool,
        functional: Bool,
        ramGB: Int,
        tokensSec: Double,
        arch: String
    ) {
        self.modelID = modelID
        self.os = os
        self.ssdHealthPct = ssdHealthPct
        self.cosmeticWear = cosmeticWear
        self.batteryCycles = batteryCycles
        self.needsRepair = needsRepair
        self.functional = functional
        self.ramGB = ramGB
        self.tokensSec = tokensSec
        self.arch = arch
    }
}
