#!/usr/bin/env python3
"""
r3mac-manifest-sync - Generate language-specific constants from r3mac_manifest.json.

Reads scripts/r3mac_manifest.json and emits:
  - ui/r3mac-manifest.ts       TypeScript constants for the HTML prototype
  - ui/r3mac-manifest.js       Plain JS global for the standalone HTML prototype (file:// safe)
  - app-swift/Sources/R3macModels/ManifestGenerated.swift  Swift Codable structs

Usage:
  python3 scripts/generate_manifest_bindings.py
"""

import json
import os
import sys

MANIFEST_PATH = os.path.join(os.path.dirname(__file__), "r3mac_manifest.json")
TS_OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "r3mac-manifest.ts")
JS_OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "r3mac-manifest.js")
SWIFT_OUT = os.path.join(os.path.dirname(__file__), "..", "app-swift", "Sources", "R3macModels", "ManifestGenerated.swift")

HEADER_TS = """// Auto-generated from scripts/r3mac_manifest.json — DO NOT EDIT BY HAND
// Run: python3 scripts/generate_manifest_bindings.py

export interface Manifest {
  manifestVersion: string;
  lastUpdated: string;
  whatsappContact: string;
  agencyNode: AgencyNode;
  gradingRules: GradingRules;
  models: { [key: string]: ModelSpec };
  apps: AppSpec[];
  tiers: { [key: string]: TierSpec };
}

export interface AgencyNode {
  hostname: string;
  endpoint: string;
  serverTokensSec: number;
}

export interface GradingRules {
  machineGrades: { [grade: string]: MachineGrade };
  baseValuesZAR: { [model: string]: number };
}

export interface MachineGrade {
  label: string;
  multiplier: number;
  criteria: string;
}

export interface ModelSpec {
  id: string;
  displaySize: string;
  quant: string;
  minRAMGB: number;
  minFreeDiskGB: number;
  minTokensSec: number;
  recommendedTier: string;
  offloadNode?: string;
  endpoint?: string;
  engineMap: { arch: string };
}

export interface AppSpec {
  id: string;
  name: string;
  subtitle: string;
  businessSubtitle: string;
  icon: string;
  minTier: "student" | "personal" | "business" | "agency";
}

export interface TierSpec {
  label: string;
  badge: string;
  priceLabel: string;
  recommended?: boolean;
  description: string;
  tilesUnlocked: string[];
  upgradePath: string;
}

export const MANIFEST: Manifest = %s;
"""

HEADER_SWIFT = """// Auto-generated from scripts/r3mac_manifest.json — DO NOT EDIT BY HAND
// Run: python3 scripts/generate_manifest_bindings.py

import Foundation

// MARK: - Generated Manifest Types

public struct ManifestGenerated: Codable {
    public let manifestVersion: String
    public let manifestId: String?
    public let lastUpdated: String
    public let updated: String?
    public let updatedBy: String?
    public let minAppVersion: String?
    public let forceUpdateBelow: String?
    public let whatsappContact: String
    public let agencyNode: AgencyNodeGenerated
    public let gradingRules: GradingRulesGenerated
    public let models: [String: ModelSpecGenerated]
    public let healthRules: [String: HealthRuleGenerated]?
    public let repairActions: [RepairActionGenerated]?
    public let mcpServers: [String: MCPServerGenerated]?
    public let agentSkills: [String: [String: String]]?
    public let apps: [AppSpecGenerated]
    public let tiers: [String: TierSpecGenerated]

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

public struct HealthRuleGenerated: Codable {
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

public struct RepairActionGenerated: Codable, Identifiable {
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

public struct MCPServerGenerated: Codable, Identifiable {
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

public struct AgencyNodeGenerated: Codable {
    public let hostname: String
    public let endpoint: String
    public let serverTokensSec: Int
}

public struct GradingRulesGenerated: Codable {
    public let machineGrades: [String: MachineGradeGenerated]
    public let baseValuesZAR: [String: Int]
}

public struct MachineGradeGenerated: Codable {
    public let label: String
    public let multiplier: Double
    public let criteria: String
}

public struct ModelSpecGenerated: Codable {
    public let id: String
    public let displaySize: String
    public let quant: String
    public let minRAMGB: Int
    public let minFreeDiskGB: Int
    public let minTokensSec: Int
    public let recommendedTier: String
    public let offloadNode: String?
    public let endpoint: String?
    public let engineMap: [String: String]
}

public struct AppSpecGenerated: Codable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let businessSubtitle: String
    public let icon: String
    public let minTier: String
}

public struct TierSpecGenerated: Codable {
    public let label: String
    public let badge: String
    public let priceLabel: String
    public let priceType: String?
    public let recommended: Bool?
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
}

// MARK: - Generated Manifest Data (single source of truth)

// Embedded JSON from scripts/r3mac_manifest.json
public let MANIFEST_GENERATED_JSON: String = %s

public var MANIFEST_GENERATED: ManifestGenerated? {
    guard let data = MANIFEST_GENERATED_JSON.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(ManifestGenerated.self, from: data)
}
"""

def pascal_to_snake(name: str) -> str:
    """Convert camelCase/PascalCase to snake_case."""
    result = []
    for i, ch in enumerate(name):
        if ch.isupper() and i > 0:
            result.append("_")
        result.append(ch.lower())
    return "".join(result)

def swift_json_string(value, indent=0):
    """Convert a Python value to a Swift string literal containing JSON."""
    import json as _json
    json_str = _json.dumps(value, indent=2)
    # Escape for Swift string literal
    escaped = json_str.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return f'"{escaped}"'

def to_swift_type(value, indent=0):
    """Convert a Python value to Swift literal (for inline use)."""
    sp = "    " * indent
    if isinstance(value, bool):
        return "true" if value else "false"
    elif isinstance(value, int):
        return str(value)
    elif isinstance(value, float):
        return str(value)
    elif isinstance(value, str):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"')
        return f'"{escaped}"'
    elif isinstance(value, list):
        if not value:
            return "[]"
        items = [to_swift_type(v, indent + 1) for v in value]
        return "[" + ", ".join(items) + "]"
    elif isinstance(value, dict):
        if not value:
            return "[:]"
        pairs = []
        for k, v in value.items():
            ks = to_swift_type(k, indent + 1)
            vs = to_swift_type(v, indent + 1)
            pairs.append(f"{ks}: {vs}")
        return "[" + ", ".join(pairs) + "]"
    else:
        return '""'

def to_ts_value(value, indent=0):
    """Convert a Python value to TypeScript literal."""
    sp = "  " * indent
    if isinstance(value, bool):
        return "true" if value else "false"
    elif isinstance(value, int):
        return str(value)
    elif isinstance(value, float):
        return str(value)
    elif isinstance(value, str):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"')
        return f'"{escaped}"'
    elif isinstance(value, list):
        if not value:
            return "[]"
        items = [to_ts_value(v, indent + 1) for v in value]
        return "[\n" + ",\n".join(sp + "  " + it for it in items) + "\n" + sp + "]"
    elif isinstance(value, dict):
        if not value:
            return "{}"
        pairs = []
        for k, v in value.items():
            ks = to_ts_value(k, indent + 1)
            vs = to_ts_value(v, indent + 1)
            pairs.append(f"{ks}: {vs}")
        return "{\n" + ",\n".join(sp + "  " + p for p in pairs) + "\n" + sp + "}"
    else:
        return '""'

HEADER_JS = """// Auto-generated from scripts/r3mac_manifest.json — DO NOT EDIT BY HAND
// Run: python3 scripts/generate_manifest_bindings.py
// Plain JS global so the standalone HTML prototype works over file:// (no bundler/fetch).
window.R3MAC_MANIFEST = %s;
"""

def main():
    if not os.path.exists(MANIFEST_PATH):
        print(f"ERROR: Manifest not found at {MANIFEST_PATH}", file=sys.stderr)
        sys.exit(1)

    with open(MANIFEST_PATH) as f:
        manifest = json.load(f)

    # --- TypeScript output ---
    ts_body = HEADER_TS % to_ts_value(manifest)
    os.makedirs(os.path.dirname(TS_OUT), exist_ok=True)
    with open(TS_OUT, "w") as f:
        f.write(ts_body)
    print(f"✅ Generated {TS_OUT}")

    # --- Plain JS output (for standalone HTML prototype over file://) ---
    js_body = HEADER_JS % json.dumps(manifest, indent=2)
    os.makedirs(os.path.dirname(JS_OUT), exist_ok=True)
    with open(JS_OUT, "w") as f:
        f.write(js_body)
    print(f"✅ Generated {JS_OUT}")

    # --- Swift output ---
    swift_body = HEADER_SWIFT % swift_json_string(manifest)
    os.makedirs(os.path.dirname(SWIFT_OUT), exist_ok=True)
    with open(SWIFT_OUT, "w") as f:
        f.write(swift_body)
    print(f"✅ Generated {SWIFT_OUT}")

    print("\n✅ Manifest bindings generated successfully.")
    print("   Next: verify with `go test ./...` (engine-go) and `swift build` (app-swift)")

if __name__ == "__main__":
    main()
