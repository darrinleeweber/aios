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
  "last_updated": "2026-11-17T12:00:00Z",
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
      "description": "Basic access to Study, Write, Research, Revise & Create",
      "tiles_unlocked": [
        "study",
        "write",
        "research",
        "revise",
        "create"
      ],
      "upgrade_path": "personal"
    },
    "personal": {
      "label": "Personal",
      "badge": "Pro / Personal",
      "price_label": "R249 / month",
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
      "upgrade_path": "business"
    },
    "business": {
      "label": "Business",
      "badge": "Business Tier",
      "price_label": "R499 / month",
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
        "admin"
      ],
      "upgrade_path": "agency"
    },
    "agency": {
      "label": "Agency / Server",
      "badge": "Agency Server",
      "price_label": "Custom Fleet",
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
        "admin"
      ],
      "upgrade_path": ""
    }
  }
};
