import SwiftUI
import Foundation

/// Store for model download/install state via install_script.sh.
@MainActor
final class InstallStore: ObservableObject {
    @Published var isModelInstalled: Bool = false
    @Published var isInstalling: Bool = false
    @Published var installProgress: Double = 0.0
    @Published var installStatus: String = ""

    private var progressTimer: Timer?

    func runModelInstall(modelArtifact: String, modelUrl: String, scriptPath: String = "/Volumes/2TB_NVMe/r3mac/AIOS/scripts/install_script.sh") {
        guard !modelArtifact.isEmpty else { return }

        isInstalling = true
        installProgress = 0.0
        installStatus = "Preparing install..."

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = [scriptPath, "--model", modelArtifact, "--url", modelUrl]

        let pipe = Pipe()
        process.standardOutput = pipe

        // Simulate progress while download runs
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            MainActor.assumeIsolated {
                if self.installProgress < 0.7 {
                    self.installProgress += 0.1
                }
            }
        }

        do {
            try process.run()
            process.waitUntilExit()
            progressTimer?.invalidate()
            progressTimer = nil
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8),
               let jsonData = output.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] {
                let downloadStatus = json["download_status"] as? String ?? "failed"
                let installed = json["installed"] as? Bool ?? false
                self.isInstalling = false
                self.installProgress = installed ? 1.0 : 0.0
                if installed {
                    self.installStatus = "Model installed successfully"
                } else {
                    self.installStatus = "Install failed: \(downloadStatus)"
                }
            }
        } catch {
            progressTimer?.invalidate()
            progressTimer = nil
            self.isInstalling = false
            self.installProgress = 0.0
            self.installStatus = "Install failed: \(error.localizedDescription)"
        }
    }
}
