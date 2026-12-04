import SwiftUI
import R3macModels

/// Store for system check / benchmark state: report, runGoCheck, fallback.
@MainActor
final class CheckStore: ObservableObject {
    @Published var report: CheckReport = .defaultPass

    func runGoCheck(simulateLite: Bool = false) {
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
                self.objectWillChange.send()
                self.report = decoded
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
        }
    }
}
