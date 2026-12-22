// Auto-generated from scripts/r3mac_manifest.json — DO NOT EDIT BY HAND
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

export const MANIFEST: Manifest = {
  "manifest_version": "3.2.0",
  "manifest_id": "r3mac-learner-hub-main",
  "last_updated": "2026-11-17T12:00:00Z",
  "updated": "2026-12-21T23:46:00+02:00",
  "updated_by": "r3mac-admin",
  "min_app_version": "1.0.0",
  "force_update_below": "0.9.0",
  "whatsapp_contact": "+27 62 046 0983",
  "agency_node": {
    "hostname": "agency-r3mac.node",
    "endpoint": "http://192.168.1.101:11434",
    "server_tokens_sec": 28
  },
  "grading_rules": {
    "machine_grades": {
      "A+": {
        "label": "Pristine / AI-Ready",
        "multiplier": 1.1,
        "criteria": "Native Sequoia support, SSD Health >95%, No cosmetic wear."
      },
      "A": {
        "label": "Revive Grade",
        "multiplier": 1.0,
        "criteria": "OCLP Sequoia, SSD Health >80%, Minor cosmetic wear."
      },
      "B": {
        "label": "Learner Grade",
        "multiplier": 0.8,
        "criteria": "Functional, Battery cycles >500, Staingate/Minor dents."
      },
      "C": {
        "label": "Project Grade",
        "multiplier": 0.5,
        "criteria": "Needs hardware repair (Butterfly keyboard, failing battery, cracked glass)."
      }
    },
    "base_values_zar": {
      "mbp_13_2015": 3500,
      "mbp_13_2017": 5200,
      "mbp_15_2015": 5500,
      "imac_27_2015": 8500,
      "mba_13_2017": 3200
    }
  },
  "models": {
    "pass": {
      "id": "llama3.1:8b",
      "display_size": "4.9GB",
      "quant": "Q4_K_M Quant Compatible",
      "min_ram_gb": 16,
      "min_free_disk_gb": 20,
      "min_tokens_sec": 15,
      "recommended_tier": "student",
      "engine_map": {
        "arm64": "mlx-community/Meta-Llama-3.1-8B-Instruct-4bit",
        "x86_64": "Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf"
      }
    },
    "lite": {
      "id": "llama3.2:3b",
      "display_size": "2.0GB",
      "quant": "Q4_K_M / Server Offload",
      "min_ram_gb": 8,
      "min_free_disk_gb": 10,
      "min_tokens_sec": 8,
      "recommended_tier": "student",
      "offload_node": "agency-r3mac.node",
      "endpoint": "http://192.168.1.101:11434",
      "engine_map": {
        "arm64": "mlx-community/Llama-3.2-3B-Instruct-4bit",
        "x86_64": "Llama-3.2-3B-Instruct-Q4_K_M.gguf"
      }
    },
    "fail": {
      "id": "agency_server_ai",
      "offload_node": "agency-r3mac.node",
      "endpoint": "http://192.168.1.101:11434"
    }
  },
  "health_rules": {
    "Pass": {
      "min_ram_gb": 16,
      "min_disk_free_gb": 20,
      "min_tokens_per_sec": 15,
      "default_model": "llama3.1:8b"
    },
    "Lite": {
      "min_ram_gb": 8,
      "min_disk_free_gb": 10,
      "min_tokens_per_sec": 8,
      "default_model": "llama3.2:3b"
    },
    "Fail": {
      "action": "show_upgrade_tile",
      "fallback": "agency_server_ai"
    }
  },
  "repair_actions": [
    {
      "issue": "ollama_not_running",
      "label": "Ollama stopped",
      "fix": "restart_ollama_daemon"
    },
    {
      "issue": "model_missing",
      "label": "Model missing",
      "fix": "pull_model"
    },
    {
      "issue": "disk_full",
      "label": "Disk space low",
      "fix": "clear_temp_cache"
    },
    {
      "issue": "app_missing",
      "label": "App uninstalled",
      "fix": "reinstall_app"
    },
    {
      "issue": "manifest_outdated",
      "label": "Manifest outdated",
      "fix": "sync_manifest"
    }
  ],
  "mcp_servers": {
    "@agentmemory/mcp": {
      "name": "AgentMemory MCP",
      "package": "@agentmemory/mcp",
      "description": "Persistent key-value & vector memory recall for AI coding agents",
      "tools": [
        "memory_recall",
        "memory_smart_search",
        "memory_slot_list"
      ]
    },
    "ai-memory": {
      "name": "ai-memory MCP",
      "package": "ai-memory",
      "description": "Cross-project agent profiling, OKF v0.3 knowledge bundles, and inter-agent inbox queue",
      "tools": [
        "profile_agent",
        "okf_query",
        "agent_inbox_send",
        "agent_inbox_read"
      ]
    },
    "agent-desktop": {
      "name": "agent-desktop macOS VM Sandbox MCP",
      "package": "agent-desktop-mcp",
      "description": "Exposes desktop observation, window control, keyboard, mouse, and system events over MCP",
      "tools": [
        "desktop_observe",
        "window_control",
        "send_input_events"
      ]
    },
    "search-mcp": {
      "name": "Parallel AI Search MCP",
      "package": "search-mcp",
      "description": "Structured web search integration for open-code agents",
      "tools": [
        "web_search_structured",
        "extract_page_content"
      ]
    },
    "opencommit-mcp": {
      "name": "OpenCommit MCP",
      "package": "opencommit",
      "description": "Automated conventional commit message generation using LLM models",
      "tools": [
        "generate_commit_message"
      ]
    }
  },
  "agent_skills": {
    "memory_skills": {
      "remember_recall": "Explicit technical decision & preference recording (/remember, /recall)",
      "session_history": "Session handoff summaries & recap (/session-history, /recap)",
      "handoff_lesson": "Cross-agent debugging logs & lesson capturing (/handoff, /lesson)",
      "forget": "Verifiable memory deletion (/forget)"
    },
    "beacon_memory": {
      "self_improving_layer": "Beacon self-improving memory layer converting repeated fixes into skills across harnesses"
    },
    "obsidian_integration": {
      "obsidian_skills": "Reading/writing Markdown notes, JSON Canvas files, and Obsidian Bases",
      "obsidian_second_brain": "Persistent vault memory engine & shared Crew logbook for multi-agent coordination"
    },
    "git_developer_automation": {
      "gitpmoji": "Emoji-enhanced Git commits with AI suggestions",
      "auto_commit_gaia": "Automated background commit workflows for active repositories"
    },
    "macOS_sandboxing_virtualization": {
      "ghostvm_vmctl": "GhostVM APFS copy-on-write macOS VM cloning (vmctl init/snapshot/start)",
      "openclaw_lume": "Headless macOS VM provisioning & SSH orchestration (lume create/run)"
    },
    "local_inference_runtime": {
      "ollama_runtime": "Native Ollama model lifecycle and prompt execution",
      "llamacpp_runtime": "High-performance llama.cpp C/C++ engine execution for Apple Silicon"
    }
  },
  "apps": [
    {
      "id": "study",
      "name": "Study",
      "subtitle": "Flashcards & Notes",
      "business_subtitle": "Learning modules",
      "icon": "book",
      "min_tier": "student"
    },
    {
      "id": "write",
      "name": "Write",
      "subtitle": "Drafting & editing",
      "business_subtitle": "Editor & Notes",
      "icon": "edit",
      "min_tier": "student"
    },
    {
      "id": "research",
      "name": "Research",
      "subtitle": "Sources & Insights",
      "business_subtitle": "Knowledge lookup",
      "icon": "search",
      "min_tier": "student"
    },
    {
      "id": "revise",
      "name": "Revise",
      "subtitle": "Improve & Feedback",
      "business_subtitle": "Review & edit",
      "icon": "refresh",
      "min_tier": "student"
    },
    {
      "id": "create",
      "name": "Create",
      "subtitle": "Generate Content",
      "business_subtitle": "Content generator",
      "icon": "sparkles",
      "min_tier": "student"
    },
    {
      "id": "gimp",
      "name": "GIMP",
      "subtitle": "Image Editor",
      "business_subtitle": "Image editor",
      "icon": "image",
      "min_tier": "personal"
    },
    {
      "id": "krita",
      "name": "Krita",
      "subtitle": "Digital Painting",
      "business_subtitle": "Digital painting",
      "icon": "brush",
      "min_tier": "personal"
    },
    {
      "id": "workflows",
      "name": "AI Workflows",
      "subtitle": "Advanced AI Pipelines",
      "business_subtitle": "Automations & pipelines",
      "icon": "workflow",
      "min_tier": "personal"
    },
    {
      "id": "zoho",
      "name": "Zoho Books",
      "subtitle": "Finance & invoices",
      "business_subtitle": "Finance & invoices",
      "icon": "ledger",
      "min_tier": "business"
    },
    {
      "id": "invoices",
      "name": "Invoices",
      "subtitle": "Invoicing & quotes",
      "business_subtitle": "Invoices & quotes",
      "icon": "receipt",
      "min_tier": "business"
    },
    {
      "id": "clients",
      "name": "Clients",
      "subtitle": "Client records",
      "business_subtitle": "Client management",
      "icon": "people",
      "min_tier": "business"
    },
    {
      "id": "admin",
      "name": "Admin Panel",
      "subtitle": "Users, roles & permissions",
      "business_subtitle": "Users, roles & permissions",
      "icon": "shield",
      "min_tier": "business"
    }
  ],
  "tiers": {
    "student": {
      "label": "Student",
      "badge": "Free / Student Plan",
      "price_label": "Free / One-Time Setup",
      "price_type": "one_time",
      "description": "Basic access to Study, Write, Research, Revise & Create",
      "tiles_unlocked": [
        "study",
        "write",
        "research",
        "revise",
        "create"
      ],
      "tiles_locked": [
        "gimp",
        "krita",
        "workflows",
        "zoho",
        "invoices",
        "clients",
        "admin"
      ],
      "apps": [
        "ollama",
        "notes",
        "browser",
        "pdf-reader"
      ],
      "models": [
        "llama3.2:3b",
        "llama3.1:8b"
      ],
      "mcps": [
        "search-mcp",
        "opencommit-mcp"
      ],
      "skills": [
        "memory_skills.remember_recall",
        "obsidian_integration.obsidian_skills",
        "git_developer_automation.gitpmoji",
        "local_inference_runtime.ollama_runtime"
      ],
      "max_macs": 1,
      "upgrade_path": "personal"
    },
    "personal": {
      "label": "Personal",
      "badge": "Pro / Personal",
      "price_label": "R249 / month",
      "price_type": "one_time_plus_updates",
      "recommended": true,
      "description": "Access all core apps + GIMP, Krita & AI Workflows",
      "tiles_unlocked": [
        "study",
        "write",
        "research",
        "revise",
        "create",
        "gimp",
        "krita",
        "workflows"
      ],
      "tiles_locked": [
        "zoho",
        "invoices",
        "clients",
        "admin"
      ],
      "apps": [
        "ollama",
        "gimp",
        "krita",
        "notes",
        "browser",
        "pdf-reader"
      ],
      "models": [
        "llama3.2:3b",
        "llama3.1:8b"
      ],
      "mcps": [
        "@agentmemory/mcp",
        "search-mcp",
        "opencommit-mcp"
      ],
      "skills": [
        "memory_skills.remember_recall",
        "memory_skills.session_history",
        "obsidian_integration.obsidian_skills",
        "obsidian_integration.obsidian_second_brain",
        "git_developer_automation.gitpmoji",
        "local_inference_runtime.ollama_runtime",
        "local_inference_runtime.llamacpp_runtime"
      ],
      "max_macs": 1,
      "upgrade_path": "business"
    },
    "business": {
      "label": "Business",
      "badge": "Business Tier",
      "price_label": "R499 / month",
      "price_type": "setup_plus_support",
      "description": "Full workstation + Zoho Books, Admin Panel & Proxmox-ready",
      "tiles_unlocked": [
        "study",
        "write",
        "research",
        "revise",
        "create",
        "gimp",
        "krita",
        "workflows",
        "zoho",
        "invoices",
        "clients",
        "admin"
      ],
      "tiles_locked": [],
      "apps": [
        "ollama",
        "gimp",
        "krita",
        "zoho-books",
        "notes",
        "browser",
        "pdf-reader"
      ],
      "models": [
        "llama3.1:8b",
        "mistral:7b"
      ],
      "mcps": [
        "@agentmemory/mcp",
        "ai-memory",
        "search-mcp",
        "opencommit-mcp"
      ],
      "skills": [
        "memory_skills.remember_recall",
        "memory_skills.session_history",
        "memory_skills.handoff_lesson",
        "beacon_memory.self_improving_layer",
        "obsidian_integration.obsidian_second_brain",
        "git_developer_automation.auto_commit_gaia",
        "macOS_sandboxing_virtualization.ghostvm_vmctl",
        "local_inference_runtime.ollama_runtime",
        "local_inference_runtime.llamacpp_runtime"
      ],
      "max_macs": 3,
      "upgrade_path": "agency"
    },
    "agency": {
      "label": "Agency / Server",
      "badge": "Agency Server",
      "price_label": "Custom Fleet",
      "price_type": "monthly_management",
      "description": "Multi-Mac management, custom manifest & agency-r3mac.node cluster",
      "tiles_unlocked": [
        "study",
        "write",
        "research",
        "revise",
        "create",
        "gimp",
        "krita",
        "workflows",
        "zoho",
        "invoices",
        "clients",
        "admin"
      ],
      "tiles_locked": [],
      "apps": [
        "ollama",
        "gimp",
        "krita",
        "zoho-books",
        "notes",
        "browser",
        "pdf-reader",
        "proxmox-agent"
      ],
      "models": [
        "llama3.1:8b",
        "mistral:7b",
        "llama3.1:70b"
      ],
      "mcps": [
        "@agentmemory/mcp",
        "ai-memory",
        "agent-desktop",
        "search-mcp",
        "opencommit-mcp"
      ],
      "skills": [
        "memory_skills.remember_recall",
        "memory_skills.session_history",
        "memory_skills.handoff_lesson",
        "memory_skills.forget",
        "beacon_memory.self_improving_layer",
        "obsidian_integration.obsidian_second_brain",
        "git_developer_automation.auto_commit_gaia",
        "macOS_sandboxing_virtualization.ghostvm_vmctl",
        "macOS_sandboxing_virtualization.openclaw_lume",
        "local_inference_runtime.ollama_runtime",
        "local_inference_runtime.llamacpp_runtime"
      ],
      "max_macs": 50,
      "upgrade_path": ""
    }
  }
};
