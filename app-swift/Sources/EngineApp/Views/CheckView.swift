import SwiftUI
import EngineClient

/// Check view: machine spec input form + async evaluation + results display.
struct CheckView: View {
    @State private var client = EngineClient()
    @State private var result: GradeResult?
    @State private var errorMessage: String?
    @State private var isEvaluating = false

    // Form state
    @State private var modelID = "mbp_13_2015"
    @State private var os = "native_sequoia"
    @State private var ssdHealthPct = 98
    @State private var cosmeticWear = "none"
    @State private var batteryCycles = 2000
    @State private var needsRepair = false
    @State private var functional = true
    @State private var ramGB = 32
    @State private var tokensSec = 40.0
    @State private var arch = "arm64"

    let osOptions = ["native_sequoia", "oclp_sequoia", "other"]
    let wearOptions = ["none", "minor", "major"]
    let archOptions = ["arm64", "x86_64"]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Input form
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Machine Spec").font(.headline)

                        LabeledContent("Model ID") {
                            TextField("mbp_13_2015", text: $modelID)
                                .textFieldStyle(.roundedBorder)
                        }

                        LabeledContent("OS Support") {
                            Picker("OS", selection: $os) {
                                ForEach(osOptions, id: \.self) { option in
                                    Text(option).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        LabeledContent("SSD Health (%)") {
                            Slider(value: Binding(
                                get: { Double(ssdHealthPct) },
                                set: { ssdHealthPct = Int($0) }
                            ), in: 0...100, step: 1)
                            Text("\(ssdHealthPct)%")
                                .font(.caption)
                                .monospacedDigit()
                        }

                        LabeledContent("Cosmetic Wear") {
                            Picker("Wear", selection: $cosmeticWear) {
                                ForEach(wearOptions, id: \.self) { option in
                                    Text(option.capitalized).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        LabeledContent("Battery Cycles") {
                            TextField("2000", value: $batteryCycles, format: .number)
                                .textFieldStyle(.roundedBorder)
                        }

                        LabeledContent("Needs Repair") {
                            Toggle("", isOn: $needsRepair)
                        }

                        LabeledContent("Functional") {
                            Toggle("", isOn: $functional)
                        }

                        LabeledContent("RAM (GB)") {
                            TextField("32", value: $ramGB, format: .number)
                                .textFieldStyle(.roundedBorder)
                        }

                        LabeledContent("Tokens/sec") {
                            TextField("40.0", value: $tokensSec, format: .number)
                                .textFieldStyle(.roundedBorder)
                        }

                        LabeledContent("Architecture") {
                            Picker("Arch", selection: $arch) {
                                ForEach(archOptions, id: \.self) { option in
                                    Text(option).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    .padding()

                    // Evaluate button
                    Button(action: evaluate) {
                        HStack {
                            if isEvaluating {
                                ProgressView().scaleEffect(0.8)
                            }
                            Text(isEvaluating ? "Evaluating…" : "Evaluate")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isEvaluating)
                    .padding()

                    // Error display
                    if let errorMessage {
                        VStack(alignment: .leading, spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                        .padding()
                        .background(.red.opacity(0.1))
                        .cornerRadius(8)
                        .padding(.horizontal)
                    }

                    // Results display
                    if let result {
                        Divider().padding(.vertical)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Results").font(.headline)

                            ResultRow(label: "Manifest", value: result.manifestVersion)
                            ResultRow(label: "Machine Grade", value: result.machineGrade)
                            ResultRow(label: "Machine Label", value: result.machineLabel)
                            ResultRow(label: "Multiplier", value: String(format: "%.1f×", result.multiplier))
                            ResultRow(label: "Model ID", value: result.modelId)
                            ResultRow(label: "Base Value", value: "\(result.baseValue)")
                            ResultRow(label: "Adjusted Value", value: "\(result.adjustedValue)")
                            ResultRow(label: "Engine Tier", value: result.engineTier.capitalized)
                            ResultRow(label: "Engine Model", value: result.engineModel ?? "—")
                            ResultRow(label: "Fallback Endpoint", value: result.fallbackEndpoint ?? "—")
                            ResultRow(label: "Tiles Unlocked", value: result.tilesUnlocked?.joined(separator: ", ") ?? "—")
                        }
                        .padding()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }

            if result == nil && errorMessage == nil {
                Spacer()
                Text("Enter machine specs and tap Evaluate")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Check")
    }

    private func evaluate() {
        errorMessage = nil
        result = nil
        isEvaluating = true

        Task {
            do {
                let spec = MachineSpec(
                    modelID: modelID,
                    os: os,
                    ssdHealthPct: ssdHealthPct,
                    cosmeticWear: cosmeticWear,
                    batteryCycles: batteryCycles,
                    needsRepair: needsRepair,
                    functional: functional,
                    ramGB: ramGB,
                    tokensSec: tokensSec,
                    arch: arch
                )
                let gradeResult = try await client.evaluate(spec: spec)
                await MainActor.run {
                    self.result = gradeResult
                    self.isEvaluating = false
                }
            } catch {
                await MainActor.run {
                    if let clientError = error as? EngineClientError {
                        self.errorMessage = clientError.errorDescription
                    } else {
                        self.errorMessage = error.localizedDescription
                    }
                    self.isEvaluating = false
                }
            }
        }
    }
}
