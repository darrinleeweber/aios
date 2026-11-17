import SwiftUI

/// Home view: app title, version, manifest info, quick status chips.
struct HomeView: View {
    let manifestVersion: String?

    init(manifestVersion: String? = nil) {
        self.manifestVersion = manifestVersion
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 12) {
                Image(systemName: "macbook")
                    .font(.system(size: 64))
                    .foregroundStyle(.blue)

                Text("r3mac Learner Hub")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("Native macOS client for machine grading and AI engine resolution")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let manifestVersion {
                VStack(spacing: 8) {
                    Text("Manifest v\(manifestVersion)")
                        .font(.headline)
                    Text("Loaded from scripts/r3mac_manifest.json (v3.1.0)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .background(.blue.opacity(0.05))
                .cornerRadius(8)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("What it does").font(.headline)

                HStack(spacing: 16) {
                    StatusChip(icon: "checkmark.seal", label: "Pass / Lite / Fail", color: .green)
                    StatusChip(icon: "leaf", label: "Grades A+ to C", color: .orange)
                    StatusChip(icon: "cpu", label: "MLX / llama.cpp", color: .blue)
                    StatusChip(icon: "arrow.triangle.branch", label: "Agency fallback", color: .red)
                }
            }
            .padding()

            Spacer()

            Text("Switch to the Check tab to evaluate a machine spec.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Home")
    }
}

/// Small status chip for the home view.
struct StatusChip: View {
    let icon: String
    let label: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
            Text(label)
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.15))
        .foregroundStyle(color)
        .cornerRadius(8)
    }
}
