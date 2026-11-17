import Foundation

/// Errors thrown by `EngineClient` when invoking the Go CLI or parsing output.
public enum EngineClientError: Error, LocalizedError, Sendable {
    /// The `engine-go` CLI binary could not be found at the expected path.
    case cliNotFound
    /// The CLI returned malformed JSON that could not be decoded.
    case invalidJSON(String)
    /// The CLI exited with a non-zero status; associated values are exit code and stderr.
    case executionFailed(Int, String)
    /// The manifest file at the configured path does not exist.
    case manifestMissing

    public var errorDescription: String? {
        switch self {
        case .cliNotFound:
            return "engine-go CLI not found. Build it with: cd engine-go && go build -o engine ./cmd/engine/"
        case .invalidJSON(let details):
            return "engine-go returned invalid JSON: \(details)"
        case .executionFailed(let code, let stderr):
            return "engine-go exited with code \(code): \(stderr)"
        case .manifestMissing:
            return "r3mac_manifest.json not found at the configured path"
        }
    }
}
