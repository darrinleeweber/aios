import Foundation

/// Codable mirror of the Go `GradeResult` JSON output from `engine-go`.
struct GradeResult: Codable {
    let manifestVersion: String
    let machineGrade: String   // "A+" | "A" | "B" | "C"
    let machineLabel: String
    let multiplier: Double
    let modelId: String
    let baseValue: Int
    let adjustedValue: Int     // BaseValue * Multiplier, rounded
    let engineTier: String     // "pass" | "lite" | "fail"
    let engineModel: String?   // resolved local model (empty when fallback)
    let fallbackEndpoint: String? // set when tier == fail
    let tilesUnlocked: [String]?
}

/// Codable mirror of the Go `MachineSpec` input.
struct MachineSpec: Encodable {
    let modelID: String
    let os: String             // "native_sequoia", "oclp_sequoia", "other"
    let ssdHealthPct: Int      // 0-100
    let cosmeticWear: String   // "none", "minor", "major"
    let batteryCycles: Int
    let needsRepair: Bool
    let functional: Bool
    let ramGB: Int
    let tokensSec: Double
    let arch: String           // "arm64" or "x86_64"
}
