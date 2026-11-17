import SwiftUI
import EngineClient

/// Billing view: base value, machine grade multiplier, adjusted value calculation,
/// engine tier, tier label, upgrade path hint.
struct BillingView: View {
    let result: GradeResult?

    init(result: GradeResult? = nil) {
        self.result = result
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 16) {
                Text("Billing & Value")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("Machine value calculation from manifest base values and grade multipliers")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let result {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Base Value").font(.headline)
                        ResultRow(label: "Model", value: result.modelId)
                        ResultRow(label: "Base", value: "\(result.baseValue)")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Grade Multiplier").font(.headline)
                        ResultRow(label: "Grade", value: "\(result.machineGrade) — \(result.machineLabel)")
                        ResultRow(label: "Multiplier", value: String(format: "%.1f×", result.multiplier))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Adjusted Value").font(.headline)
                        ResultRow(label: "Calculation", value: "\(result.baseValue) × \(String(format: "%.1f", result.multiplier))")
                        BillingResultRow(label: "Adjusted", value: "\(result.adjustedValue)", isHighlighted: true)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Engine").font(.headline)
                        ResultRow(label: "Tier", value: result.engineTier.capitalized)
                        ResultRow(label: "Model", value: result.engineModel ?? "—")
                        ResultRow(label: "Fallback", value: result.fallbackEndpoint ?? "—")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tier Unlocks").font(.headline)
                        ResultRow(label: "Tiles", value: result.tilesUnlocked?.joined(separator: ", ") ?? "—")
                    }
                }
                .padding()
                .background(.regularMaterial)
                .cornerRadius(12)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "dollarsign.circle")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("Evaluate a machine spec in the Check tab to see billing details.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Billing")
    }
}

/// Result row with optional highlighted styling.
private struct BillingResultRow: View {
    let label: String
    let value: String
    let isHighlighted: Bool

    init(label: String, value: String, isHighlighted: Bool = false) {
        self.label = label
        self.value = value
        self.isHighlighted = isHighlighted
    }

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 120, alignment: .leading)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(isHighlighted ? .semibold : .medium)
                .foregroundStyle(isHighlighted ? .blue : .primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 2)
    }
}
