// Auto-generated from scripts/r3mac_manifest.json — DO NOT EDIT BY HAND
// Run: python3 scripts/generate_manifest_bindings.py

import Foundation

// MARK: - Generated Manifest Types

public struct ManifestGenerated: Codable {
    public let manifestVersion: String
    public let lastUpdated: String
    public let whatsappContact: String
    public let agencyNode: AgencyNodeGenerated
    public let gradingRules: GradingRulesGenerated
    public let models: [String: ModelSpecGenerated]
    public let apps: [AppSpecGenerated]
    public let tiers: [String: TierSpecGenerated]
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
    public let recommended: Bool?
    public let description: String
    public let tilesUnlocked: [String]
    public let upgradePath: String
}

// MARK: - Generated Manifest Data (single source of truth)

// Embedded JSON from scripts/r3mac_manifest.json
public let MANIFEST_GENERATED_JSON: String = "{\n  \"manifest_version\": \"3.2.0\",\n  \"last_updated\": \"2026-11-17T12:00:00Z\",\n  \"whatsapp_contact\": \"+27 62 046 0983\",\n  \"agency_node\": {\n    \"hostname\": \"agency-r3mac.node\",\n    \"endpoint\": \"http://192.168.1.101:11434\",\n    \"server_tokens_sec\": 28\n  },\n  \"grading_rules\": {\n    \"machine_grades\": {\n      \"A+\": {\n        \"label\": \"Pristine / AI-Ready\",\n        \"multiplier\": 1.1,\n        \"criteria\": \"Native Sequoia support, SSD Health >95%, No cosmetic wear.\"\n      },\n      \"A\": {\n        \"label\": \"Revive Grade\",\n        \"multiplier\": 1.0,\n        \"criteria\": \"OCLP Sequoia, SSD Health >80%, Minor cosmetic wear.\"\n      },\n      \"B\": {\n        \"label\": \"Learner Grade\",\n        \"multiplier\": 0.8,\n        \"criteria\": \"Functional, Battery cycles >500, Staingate/Minor dents.\"\n      },\n      \"C\": {\n        \"label\": \"Project Grade\",\n        \"multiplier\": 0.5,\n        \"criteria\": \"Needs hardware repair (Butterfly keyboard, failing battery, cracked glass).\"\n      }\n    },\n    \"base_values_zar\": {\n      \"mbp_13_2015\": 3500,\n      \"mbp_13_2017\": 5200,\n      \"mbp_15_2015\": 5500,\n      \"imac_27_2015\": 8500,\n      \"mba_13_2017\": 3200\n    }\n  },\n  \"models\": {\n    \"pass\": {\n      \"id\": \"llama3.1:8b\",\n      \"display_size\": \"4.9GB\",\n      \"quant\": \"Q4_K_M Quant Compatible\",\n      \"min_ram_gb\": 16,\n      \"min_free_disk_gb\": 20,\n      \"min_tokens_sec\": 15,\n      \"recommended_tier\": \"student\",\n      \"engine_map\": {\n        \"arm64\": \"mlx-community/Meta-Llama-3.1-8B-Instruct-4bit\",\n        \"x86_64\": \"Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf\"\n      }\n    },\n    \"lite\": {\n      \"id\": \"llama3.2:3b\",\n      \"display_size\": \"2.0GB\",\n      \"quant\": \"Q4_K_M / Server Offload\",\n      \"min_ram_gb\": 8,\n      \"min_free_disk_gb\": 10,\n      \"min_tokens_sec\": 8,\n      \"recommended_tier\": \"student\",\n      \"offload_node\": \"agency-r3mac.node\",\n      \"endpoint\": \"http://192.168.1.101:11434\",\n      \"engine_map\": {\n        \"arm64\": \"mlx-community/Llama-3.2-3B-Instruct-4bit\",\n        \"x86_64\": \"Llama-3.2-3B-Instruct-Q4_K_M.gguf\"\n      }\n    },\n    \"fail\": {\n      \"id\": \"agency_server_ai\",\n      \"offload_node\": \"agency-r3mac.node\",\n      \"endpoint\": \"http://192.168.1.101:11434\"\n    }\n  },\n  \"apps\": [\n    {\n      \"id\": \"study\",\n      \"name\": \"Study\",\n      \"subtitle\": \"Flashcards & Notes\",\n      \"business_subtitle\": \"Learning modules\",\n      \"icon\": \"book\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"write\",\n      \"name\": \"Write\",\n      \"subtitle\": \"Drafting & editing\",\n      \"business_subtitle\": \"Editor & Notes\",\n      \"icon\": \"edit\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"research\",\n      \"name\": \"Research\",\n      \"subtitle\": \"Sources & Insights\",\n      \"business_subtitle\": \"Knowledge lookup\",\n      \"icon\": \"search\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"revise\",\n      \"name\": \"Revise\",\n      \"subtitle\": \"Improve & Feedback\",\n      \"business_subtitle\": \"Review & edit\",\n      \"icon\": \"refresh\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"create\",\n      \"name\": \"Create\",\n      \"subtitle\": \"Generate Content\",\n      \"business_subtitle\": \"Content generator\",\n      \"icon\": \"sparkles\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"gimp\",\n      \"name\": \"GIMP\",\n      \"subtitle\": \"Image Editor\",\n      \"business_subtitle\": \"Image editor\",\n      \"icon\": \"image\",\n      \"min_tier\": \"personal\"\n    },\n    {\n      \"id\": \"krita\",\n      \"name\": \"Krita\",\n      \"subtitle\": \"Digital Painting\",\n      \"business_subtitle\": \"Digital painting\",\n      \"icon\": \"brush\",\n      \"min_tier\": \"personal\"\n    },\n    {\n      \"id\": \"workflows\",\n      \"name\": \"AI Workflows\",\n      \"subtitle\": \"Advanced AI Pipelines\",\n      \"business_subtitle\": \"Automations & pipelines\",\n      \"icon\": \"workflow\",\n      \"min_tier\": \"personal\"\n    },\n    {\n      \"id\": \"zoho\",\n      \"name\": \"Zoho Books\",\n      \"subtitle\": \"Finance & invoices\",\n      \"business_subtitle\": \"Finance & invoices\",\n      \"icon\": \"ledger\",\n      \"min_tier\": \"business\"\n    },\n    {\n      \"id\": \"admin\",\n      \"name\": \"Admin Panel\",\n      \"subtitle\": \"Users, roles & permissions\",\n      \"business_subtitle\": \"Users, roles & permissions\",\n      \"icon\": \"shield\",\n      \"min_tier\": \"business\"\n    }\n  ],\n  \"tiers\": {\n    \"student\": {\n      \"label\": \"Student\",\n      \"badge\": \"Free / Student Plan\",\n      \"price_label\": \"Free / One-Time Setup\",\n      \"description\": \"Basic access to Study, Write, Research, Revise & Create\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\"\n      ],\n      \"upgrade_path\": \"personal\"\n    },\n    \"personal\": {\n      \"label\": \"Personal\",\n      \"badge\": \"Pro / Personal\",\n      \"price_label\": \"R249 / month\",\n      \"recommended\": true,\n      \"description\": \"Access all core apps + GIMP, Krita & AI Workflows\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\",\n        \"gimp\",\n        \"krita\",\n        \"workflows\"\n      ],\n      \"upgrade_path\": \"business\"\n    },\n    \"business\": {\n      \"label\": \"Business\",\n      \"badge\": \"Business Tier\",\n      \"price_label\": \"R499 / month\",\n      \"description\": \"Full workstation + Zoho Books, Admin Panel & Proxmox-ready\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\",\n        \"gimp\",\n        \"krita\",\n        \"workflows\",\n        \"zoho\",\n        \"admin\"\n      ],\n      \"upgrade_path\": \"agency\"\n    },\n    \"agency\": {\n      \"label\": \"Agency / Server\",\n      \"badge\": \"Agency Server\",\n      \"price_label\": \"Custom Fleet\",\n      \"description\": \"Multi-Mac management, custom manifest & agency-r3mac.node cluster\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\",\n        \"gimp\",\n        \"krita\",\n        \"workflows\",\n        \"zoho\",\n        \"admin\"\n      ],\n      \"upgrade_path\": \"\"\n    }\n  }\n}"

public var MANIFEST_GENERATED: ManifestGenerated? {
    guard let data = MANIFEST_GENERATED_JSON.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(ManifestGenerated.self, from: data)
}
