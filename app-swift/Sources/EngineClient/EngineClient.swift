import Foundation

/// Invokes the `engine-go` CLI as a subprocess and parses its JSON output.
///
/// The CLI contract (from `engine-go/cli.go`):
///   engine -manifest <path> -model <id> -os <name> -ssd <pct> -wear <none|minor|major>
///            -battery <cycles> -repair <bool> -functional <bool> -ram <gb>
///            -tokens <tok/s> -arch <arm64|x86_64>
///
/// Output is JSON on stdout matching `GradeResult`.
public final class EngineClient: ObservableObject {
    /// Filesystem URL to the `engine-go` CLI binary.
    /// Default: `../engine-go/cmd/engine` relative to the app bundle, or a
    /// prebuilt binary at `/tmp/engine-go` during development.
    public let cliPath: URL

    /// Create an engine client.
    /// - Parameter cliPath: URL to the `engine-go` binary. Defaults to a
    ///   prebuilt binary at `/tmp/engine-go` for development convenience.
    public init(cliPath: URL? = nil) {
        if let cliPath {
            self.cliPath = cliPath
        } else if FileManager.default.fileExists(atPath: "/tmp/engine-go") {
            self.cliPath = URL(fileURLWithPath: "/tmp/engine-go")
        } else {
            self.cliPath = URL(fileURLWithPath: "../engine-go/cmd/engine")
        }
    }

    /// Evaluate a machine spec by invoking the Go CLI.
    /// - Parameter spec: The machine hardware/benchmark state to grade.
    /// - Returns: The full grading result from the Go engine.
    /// - Throws: `EngineClientError` if the CLI is missing, fails, or returns invalid JSON.
    @MainActor
    public func evaluate(spec: MachineSpec) async throws -> GradeResult {
        guard FileManager.default.fileExists(atPath: cliPath.path) else {
            throw EngineClientError.cliNotFound
        }

        let process = Process()
        process.executableURL = cliPath
        process.arguments = [
            "-manifest", "../scripts/r3mac_manifest.json",
            "-model", spec.modelID,
            "-os", spec.os,
            "-ssd", String(spec.ssdHealthPct),
            "-wear", spec.cosmeticWear,
            "-battery", String(spec.batteryCycles),
            "-repair=" + String(spec.needsRepair),
            "-functional=" + String(spec.functional),
            "-ram", String(spec.ramGB),
            "-tokens", String(spec.tokensSec),
            "-arch", spec.arch,
        ]

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            throw EngineClientError.executionFailed(-1, error.localizedDescription)
        }

        process.waitUntilExit()

        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        let stderr = String(data: stderrData, encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            throw EngineClientError.executionFailed(Int(process.terminationStatus), stderr)
        }

        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        do {
            let result = try JSONDecoder().decode(GradeResult.self, from: stdoutData)
            return result
        } catch {
            throw EngineClientError.invalidJSON(String(data: stdoutData, encoding: .utf8) ?? "")
        }
    }
}
