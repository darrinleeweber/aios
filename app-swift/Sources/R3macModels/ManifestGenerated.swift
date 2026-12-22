// Auto-generated from scripts/r3mac_manifest.json — DO NOT EDIT BY HAND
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
public let MANIFEST_GENERATED_JSON: String = "{\n  \"manifest_version\": \"3.2.0\",\n  \"manifest_id\": \"r3mac-learner-hub-main\",\n  \"last_updated\": \"2026-11-17T12:00:00Z\",\n  \"updated\": \"2026-12-21T23:46:00+02:00\",\n  \"updated_by\": \"r3mac-admin\",\n  \"min_app_version\": \"1.0.0\",\n  \"force_update_below\": \"0.9.0\",\n  \"whatsapp_contact\": \"+27 62 046 0983\",\n  \"agency_node\": {\n    \"hostname\": \"agency-r3mac.node\",\n    \"endpoint\": \"http://192.168.1.101:11434\",\n    \"server_tokens_sec\": 28\n  },\n  \"grading_rules\": {\n    \"machine_grades\": {\n      \"A+\": {\n        \"label\": \"Pristine / AI-Ready\",\n        \"multiplier\": 1.1,\n        \"criteria\": \"Native Sequoia support, SSD Health >95%, No cosmetic wear.\"\n      },\n      \"A\": {\n        \"label\": \"Revive Grade\",\n        \"multiplier\": 1.0,\n        \"criteria\": \"OCLP Sequoia, SSD Health >80%, Minor cosmetic wear.\"\n      },\n      \"B\": {\n        \"label\": \"Learner Grade\",\n        \"multiplier\": 0.8,\n        \"criteria\": \"Functional, Battery cycles >500, Staingate/Minor dents.\"\n      },\n      \"C\": {\n        \"label\": \"Project Grade\",\n        \"multiplier\": 0.5,\n        \"criteria\": \"Needs hardware repair (Butterfly keyboard, failing battery, cracked glass).\"\n      }\n    },\n    \"base_values_zar\": {\n      \"mbp_13_2015\": 3500,\n      \"mbp_13_2017\": 5200,\n      \"mbp_15_2015\": 5500,\n      \"imac_27_2015\": 8500,\n      \"mba_13_2017\": 3200\n    }\n  },\n  \"models\": {\n    \"pass\": {\n      \"id\": \"llama3.1:8b\",\n      \"display_size\": \"4.9GB\",\n      \"quant\": \"Q4_K_M Quant Compatible\",\n      \"min_ram_gb\": 16,\n      \"min_free_disk_gb\": 20,\n      \"min_tokens_sec\": 15,\n      \"recommended_tier\": \"student\",\n      \"engine_map\": {\n        \"arm64\": \"mlx-community/Meta-Llama-3.1-8B-Instruct-4bit\",\n        \"x86_64\": \"Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf\"\n      }\n    },\n    \"lite\": {\n      \"id\": \"llama3.2:3b\",\n      \"display_size\": \"2.0GB\",\n      \"quant\": \"Q4_K_M / Server Offload\",\n      \"min_ram_gb\": 8,\n      \"min_free_disk_gb\": 10,\n      \"min_tokens_sec\": 8,\n      \"recommended_tier\": \"student\",\n      \"offload_node\": \"agency-r3mac.node\",\n      \"endpoint\": \"http://192.168.1.101:11434\",\n      \"engine_map\": {\n        \"arm64\": \"mlx-community/Llama-3.2-3B-Instruct-4bit\",\n        \"x86_64\": \"Llama-3.2-3B-Instruct-Q4_K_M.gguf\"\n      }\n    },\n    \"fail\": {\n      \"id\": \"agency_server_ai\",\n      \"offload_node\": \"agency-r3mac.node\",\n      \"endpoint\": \"http://192.168.1.101:11434\"\n    }\n  },\n  \"health_rules\": {\n    \"Pass\": {\n      \"min_ram_gb\": 16,\n      \"min_disk_free_gb\": 20,\n      \"min_tokens_per_sec\": 15,\n      \"default_model\": \"llama3.1:8b\"\n    },\n    \"Lite\": {\n      \"min_ram_gb\": 8,\n      \"min_disk_free_gb\": 10,\n      \"min_tokens_per_sec\": 8,\n      \"default_model\": \"llama3.2:3b\"\n    },\n    \"Fail\": {\n      \"action\": \"show_upgrade_tile\",\n      \"fallback\": \"agency_server_ai\"\n    }\n  },\n  \"repair_actions\": [\n    {\n      \"issue\": \"ollama_not_running\",\n      \"label\": \"Ollama stopped\",\n      \"fix\": \"restart_ollama_daemon\"\n    },\n    {\n      \"issue\": \"model_missing\",\n      \"label\": \"Model missing\",\n      \"fix\": \"pull_model\"\n    },\n    {\n      \"issue\": \"disk_full\",\n      \"label\": \"Disk space low\",\n      \"fix\": \"clear_temp_cache\"\n    },\n    {\n      \"issue\": \"app_missing\",\n      \"label\": \"App uninstalled\",\n      \"fix\": \"reinstall_app\"\n    },\n    {\n      \"issue\": \"manifest_outdated\",\n      \"label\": \"Manifest outdated\",\n      \"fix\": \"sync_manifest\"\n    }\n  ],\n  \"mcp_servers\": {\n    \"@agentmemory/mcp\": {\n      \"name\": \"AgentMemory MCP\",\n      \"package\": \"@agentmemory/mcp\",\n      \"description\": \"Persistent key-value & vector memory recall for AI coding agents\",\n      \"tools\": [\n        \"memory_recall\",\n        \"memory_smart_search\",\n        \"memory_slot_list\"\n      ]\n    },\n    \"ai-memory\": {\n      \"name\": \"ai-memory MCP\",\n      \"package\": \"ai-memory\",\n      \"description\": \"Cross-project agent profiling, OKF v0.3 knowledge bundles, and inter-agent inbox queue\",\n      \"tools\": [\n        \"profile_agent\",\n        \"okf_query\",\n        \"agent_inbox_send\",\n        \"agent_inbox_read\"\n      ]\n    },\n    \"agent-desktop\": {\n      \"name\": \"agent-desktop macOS VM Sandbox MCP\",\n      \"package\": \"agent-desktop-mcp\",\n      \"description\": \"Exposes desktop observation, window control, keyboard, mouse, and system events over MCP\",\n      \"tools\": [\n        \"desktop_observe\",\n        \"window_control\",\n        \"send_input_events\"\n      ]\n    },\n    \"search-mcp\": {\n      \"name\": \"Parallel AI Search MCP\",\n      \"package\": \"search-mcp\",\n      \"description\": \"Structured web search integration for open-code agents\",\n      \"tools\": [\n        \"web_search_structured\",\n        \"extract_page_content\"\n      ]\n    },\n    \"opencommit-mcp\": {\n      \"name\": \"OpenCommit MCP\",\n      \"package\": \"opencommit\",\n      \"description\": \"Automated conventional commit message generation using LLM models\",\n      \"tools\": [\n        \"generate_commit_message\"\n      ]\n    }\n  },\n  \"agent_skills\": {\n    \"memory_skills\": {\n      \"remember_recall\": \"Explicit technical decision & preference recording (/remember, /recall)\",\n      \"session_history\": \"Session handoff summaries & recap (/session-history, /recap)\",\n      \"handoff_lesson\": \"Cross-agent debugging logs & lesson capturing (/handoff, /lesson)\",\n      \"forget\": \"Verifiable memory deletion (/forget)\"\n    },\n    \"beacon_memory\": {\n      \"self_improving_layer\": \"Beacon self-improving memory layer converting repeated fixes into skills across harnesses\"\n    },\n    \"obsidian_integration\": {\n      \"obsidian_skills\": \"Reading/writing Markdown notes, JSON Canvas files, and Obsidian Bases\",\n      \"obsidian_second_brain\": \"Persistent vault memory engine & shared Crew logbook for multi-agent coordination\"\n    },\n    \"git_developer_automation\": {\n      \"gitpmoji\": \"Emoji-enhanced Git commits with AI suggestions\",\n      \"auto_commit_gaia\": \"Automated background commit workflows for active repositories\"\n    },\n    \"macOS_sandboxing_virtualization\": {\n      \"ghostvm_vmctl\": \"GhostVM APFS copy-on-write macOS VM cloning (vmctl init/snapshot/start)\",\n      \"openclaw_lume\": \"Headless macOS VM provisioning & SSH orchestration (lume create/run)\"\n    },\n    \"local_inference_runtime\": {\n      \"ollama_runtime\": \"Native Ollama model lifecycle and prompt execution\",\n      \"llamacpp_runtime\": \"High-performance llama.cpp C/C++ engine execution for Apple Silicon\"\n    }\n  },\n  \"apps\": [\n    {\n      \"id\": \"study\",\n      \"name\": \"Study\",\n      \"subtitle\": \"Flashcards & Notes\",\n      \"business_subtitle\": \"Learning modules\",\n      \"icon\": \"book\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"write\",\n      \"name\": \"Write\",\n      \"subtitle\": \"Drafting & editing\",\n      \"business_subtitle\": \"Editor & Notes\",\n      \"icon\": \"edit\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"research\",\n      \"name\": \"Research\",\n      \"subtitle\": \"Sources & Insights\",\n      \"business_subtitle\": \"Knowledge lookup\",\n      \"icon\": \"search\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"revise\",\n      \"name\": \"Revise\",\n      \"subtitle\": \"Improve & Feedback\",\n      \"business_subtitle\": \"Review & edit\",\n      \"icon\": \"refresh\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"create\",\n      \"name\": \"Create\",\n      \"subtitle\": \"Generate Content\",\n      \"business_subtitle\": \"Content generator\",\n      \"icon\": \"sparkles\",\n      \"min_tier\": \"student\"\n    },\n    {\n      \"id\": \"gimp\",\n      \"name\": \"GIMP\",\n      \"subtitle\": \"Image Editor\",\n      \"business_subtitle\": \"Image editor\",\n      \"icon\": \"image\",\n      \"min_tier\": \"personal\"\n    },\n    {\n      \"id\": \"krita\",\n      \"name\": \"Krita\",\n      \"subtitle\": \"Digital Painting\",\n      \"business_subtitle\": \"Digital painting\",\n      \"icon\": \"brush\",\n      \"min_tier\": \"personal\"\n    },\n    {\n      \"id\": \"workflows\",\n      \"name\": \"AI Workflows\",\n      \"subtitle\": \"Advanced AI Pipelines\",\n      \"business_subtitle\": \"Automations & pipelines\",\n      \"icon\": \"workflow\",\n      \"min_tier\": \"personal\"\n    },\n    {\n      \"id\": \"zoho\",\n      \"name\": \"Zoho Books\",\n      \"subtitle\": \"Finance & invoices\",\n      \"business_subtitle\": \"Finance & invoices\",\n      \"icon\": \"ledger\",\n      \"min_tier\": \"business\"\n    },\n    {\n      \"id\": \"invoices\",\n      \"name\": \"Invoices\",\n      \"subtitle\": \"Invoicing & quotes\",\n      \"business_subtitle\": \"Invoices & quotes\",\n      \"icon\": \"receipt\",\n      \"min_tier\": \"business\"\n    },\n    {\n      \"id\": \"clients\",\n      \"name\": \"Clients\",\n      \"subtitle\": \"Client records\",\n      \"business_subtitle\": \"Client management\",\n      \"icon\": \"people\",\n      \"min_tier\": \"business\"\n    },\n    {\n      \"id\": \"admin\",\n      \"name\": \"Admin Panel\",\n      \"subtitle\": \"Users, roles & permissions\",\n      \"business_subtitle\": \"Users, roles & permissions\",\n      \"icon\": \"shield\",\n      \"min_tier\": \"business\"\n    }\n  ],\n  \"tiers\": {\n    \"student\": {\n      \"label\": \"Student\",\n      \"badge\": \"Free / Student Plan\",\n      \"price_label\": \"Free / One-Time Setup\",\n      \"price_type\": \"one_time\",\n      \"description\": \"Basic access to Study, Write, Research, Revise & Create\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\"\n      ],\n      \"tiles_locked\": [\n        \"gimp\",\n        \"krita\",\n        \"workflows\",\n        \"zoho\",\n        \"invoices\",\n        \"clients\",\n        \"admin\"\n      ],\n      \"apps\": [\n        \"ollama\",\n        \"notes\",\n        \"browser\",\n        \"pdf-reader\"\n      ],\n      \"models\": [\n        \"llama3.2:3b\",\n        \"llama3.1:8b\"\n      ],\n      \"mcps\": [\n        \"search-mcp\",\n        \"opencommit-mcp\"\n      ],\n      \"skills\": [\n        \"memory_skills.remember_recall\",\n        \"obsidian_integration.obsidian_skills\",\n        \"git_developer_automation.gitpmoji\",\n        \"local_inference_runtime.ollama_runtime\"\n      ],\n      \"max_macs\": 1,\n      \"upgrade_path\": \"personal\"\n    },\n    \"personal\": {\n      \"label\": \"Personal\",\n      \"badge\": \"Pro / Personal\",\n      \"price_label\": \"R249 / month\",\n      \"price_type\": \"one_time_plus_updates\",\n      \"recommended\": true,\n      \"description\": \"Access all core apps + GIMP, Krita & AI Workflows\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\",\n        \"gimp\",\n        \"krita\",\n        \"workflows\"\n      ],\n      \"tiles_locked\": [\n        \"zoho\",\n        \"invoices\",\n        \"clients\",\n        \"admin\"\n      ],\n      \"apps\": [\n        \"ollama\",\n        \"gimp\",\n        \"krita\",\n        \"notes\",\n        \"browser\",\n        \"pdf-reader\"\n      ],\n      \"models\": [\n        \"llama3.2:3b\",\n        \"llama3.1:8b\"\n      ],\n      \"mcps\": [\n        \"@agentmemory/mcp\",\n        \"search-mcp\",\n        \"opencommit-mcp\"\n      ],\n      \"skills\": [\n        \"memory_skills.remember_recall\",\n        \"memory_skills.session_history\",\n        \"obsidian_integration.obsidian_skills\",\n        \"obsidian_integration.obsidian_second_brain\",\n        \"git_developer_automation.gitpmoji\",\n        \"local_inference_runtime.ollama_runtime\",\n        \"local_inference_runtime.llamacpp_runtime\"\n      ],\n      \"max_macs\": 1,\n      \"upgrade_path\": \"business\"\n    },\n    \"business\": {\n      \"label\": \"Business\",\n      \"badge\": \"Business Tier\",\n      \"price_label\": \"R499 / month\",\n      \"price_type\": \"setup_plus_support\",\n      \"description\": \"Full workstation + Zoho Books, Admin Panel & Proxmox-ready\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\",\n        \"gimp\",\n        \"krita\",\n        \"workflows\",\n        \"zoho\",\n        \"invoices\",\n        \"clients\",\n        \"admin\"\n      ],\n      \"tiles_locked\": [],\n      \"apps\": [\n        \"ollama\",\n        \"gimp\",\n        \"krita\",\n        \"zoho-books\",\n        \"notes\",\n        \"browser\",\n        \"pdf-reader\"\n      ],\n      \"models\": [\n        \"llama3.1:8b\",\n        \"mistral:7b\"\n      ],\n      \"mcps\": [\n        \"@agentmemory/mcp\",\n        \"ai-memory\",\n        \"search-mcp\",\n        \"opencommit-mcp\"\n      ],\n      \"skills\": [\n        \"memory_skills.remember_recall\",\n        \"memory_skills.session_history\",\n        \"memory_skills.handoff_lesson\",\n        \"beacon_memory.self_improving_layer\",\n        \"obsidian_integration.obsidian_second_brain\",\n        \"git_developer_automation.auto_commit_gaia\",\n        \"macOS_sandboxing_virtualization.ghostvm_vmctl\",\n        \"local_inference_runtime.ollama_runtime\",\n        \"local_inference_runtime.llamacpp_runtime\"\n      ],\n      \"max_macs\": 3,\n      \"upgrade_path\": \"agency\"\n    },\n    \"agency\": {\n      \"label\": \"Agency / Server\",\n      \"badge\": \"Agency Server\",\n      \"price_label\": \"Custom Fleet\",\n      \"price_type\": \"monthly_management\",\n      \"description\": \"Multi-Mac management, custom manifest & agency-r3mac.node cluster\",\n      \"tiles_unlocked\": [\n        \"study\",\n        \"write\",\n        \"research\",\n        \"revise\",\n        \"create\",\n        \"gimp\",\n        \"krita\",\n        \"workflows\",\n        \"zoho\",\n        \"invoices\",\n        \"clients\",\n        \"admin\"\n      ],\n      \"tiles_locked\": [],\n      \"apps\": [\n        \"ollama\",\n        \"gimp\",\n        \"krita\",\n        \"zoho-books\",\n        \"notes\",\n        \"browser\",\n        \"pdf-reader\",\n        \"proxmox-agent\"\n      ],\n      \"models\": [\n        \"llama3.1:8b\",\n        \"mistral:7b\",\n        \"llama3.1:70b\"\n      ],\n      \"mcps\": [\n        \"@agentmemory/mcp\",\n        \"ai-memory\",\n        \"agent-desktop\",\n        \"search-mcp\",\n        \"opencommit-mcp\"\n      ],\n      \"skills\": [\n        \"memory_skills.remember_recall\",\n        \"memory_skills.session_history\",\n        \"memory_skills.handoff_lesson\",\n        \"memory_skills.forget\",\n        \"beacon_memory.self_improving_layer\",\n        \"obsidian_integration.obsidian_second_brain\",\n        \"git_developer_automation.auto_commit_gaia\",\n        \"macOS_sandboxing_virtualization.ghostvm_vmctl\",\n        \"macOS_sandboxing_virtualization.openclaw_lume\",\n        \"local_inference_runtime.ollama_runtime\",\n        \"local_inference_runtime.llamacpp_runtime\"\n      ],\n      \"max_macs\": 50,\n      \"upgrade_path\": \"\"\n    }\n  }\n}"

public var MANIFEST_GENERATED: ManifestGenerated? {
    guard let data = MANIFEST_GENERATED_JSON.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(ManifestGenerated.self, from: data)
}
