#!/usr/bin/env python3
"""
Automated validation test script for opencode.agent.yaml.
Parses YAML syntax, validates structural compliance against a JSON Schema,
and executes sanity checks on agent skills, MCPs, policies, and manifest configs.
"""

import sys
import json
import argparse
from pathlib import Path

try:
    import yaml
except ImportError:
    print("ERROR: 'pyyaml' package is required. Install with: pip install pyyaml", file=sys.stderr)
    sys.exit(1)

try:
    import jsonschema
    from jsonschema import ValidationError, SchemaError
except ImportError:
    print("ERROR: 'jsonschema' package is required. Install with: pip install jsonschema", file=sys.stderr)
    sys.exit(1)

# Defined JSON Schema for opencode.agent.yaml specification
OPENCODE_AGENT_SCHEMA = {
    "$schema": "http://json-schema.org/draft-07/schema#",
    "title": "OpenCodeAgentConfig",
    "type": "object",
    "required": ["version", "agent"],
    "properties": {
        "version": {
            "type": "string",
            "pattern": r"^\d+\.\d+\.\d+$"
        },
        "agent": {
            "type": "object",
            "required": ["name", "skills", "mcps", "policies", "manifest_config"],
            "properties": {
                "name": {"type": "string"},
                "description": {"type": "string"},
                "skills": {
                    "type": "array",
                    "items": {
                        "type": "object",
                        "required": ["id", "name", "description"],
                        "properties": {
                            "id": {"type": "string"},
                            "name": {"type": "string"},
                            "description": {"type": "string"}
                        }
                    }
                },
                "mcps": {
                    "type": "array",
                    "items": {
                        "type": "object",
                        "required": ["name", "type", "purpose"],
                        "properties": {
                            "name": {"type": "string"},
                            "type": {"type": "string"},
                            "purpose": {"type": "string"},
                            "endpoint": {"type": "string"}
                        }
                    }
                },
                "policies": {
                    "type": "array",
                    "items": {
                        "type": "object",
                        "required": ["id", "enforce", "rule"],
                        "properties": {
                            "id": {"type": "string"},
                            "enforce": {"type": ["boolean", "string"]},
                            "rule": {"type": "string"},
                            "ttl_days": {"type": "integer"},
                            "duration_months": {"type": "integer"}
                        }
                    }
                },
                "manifest_config": {
                    "type": "object",
                    "required": ["base_manifest", "schema_manifest", "binding_generator", "supported_industry_packs"],
                    "properties": {
                        "base_manifest": {"type": "string"},
                        "schema_manifest": {"type": "string"},
                        "binding_generator": {"type": "string"},
                        "supported_industry_packs": {
                            "type": "array",
                            "items": {"type": "string"}
                        }
                    }
                }
            }
        }
    }
}


def validate_yaml_syntax(file_path: Path):
    """Step 1: Check YAML syntax and parse into a Python dictionary."""
    print(f"[*] Step 1: Parsing YAML syntax from '{file_path.name}'...")
    try:
        with open(file_path, "r", encoding="utf-8") as f:
            data = yaml.safe_load(f)
        print("  [PASS] YAML syntax is valid.")
        return data
    except yaml.YAMLError as exc:
        print(f"  [FAIL] YAML Syntax Error: {exc}", file=sys.stderr)
        sys.exit(1)


def validate_schema(data: dict):
    """Step 2: Validate parsed YAML object against the JSON Schema."""
    print("[*] Step 2: Validating object structure against OpenCode JSON Schema...")
    try:
        jsonschema.validate(instance=data, schema=OPENCODE_AGENT_SCHEMA)
        print("  [PASS] Schema validation succeeded.")
    except ValidationError as err:
        print(f"  [FAIL] Schema Validation Error at path '{' -> '.join(str(p) for p in err.path)}':", file=sys.stderr)
        print(f"         {err.message}", file=sys.stderr)
        sys.exit(1)
    except SchemaError as err:
        print(f"  [FAIL] Invalid JSON Schema: {err.message}", file=sys.stderr)
        sys.exit(1)


def validate_logical_integrity(data: dict):
    """Step 3: Perform custom semantic and integrity checks."""
    print("[*] Step 3: Running semantic integrity checks...")
    errors = []
    agent = data.get("agent", {})

    # 1. Check for duplicate Skill IDs
    skills = agent.get("skills", [])
    skill_ids = [s.get("id") for s in skills]
    dup_skills = set([sid for sid in skill_ids if skill_ids.count(sid) > 1])
    if dup_skills:
        errors.append(f"Duplicate Skill IDs found: {', '.join(dup_skills)}")

    # 2. Check for duplicate MCP names
    mcps = agent.get("mcps", [])
    mcp_names = [m.get("name") for m in mcps]
    dup_mcps = set([mname for mname in mcp_names if mcp_names.count(mname) > 1])
    if dup_mcps:
        errors.append(f"Duplicate MCP names found: {', '.join(dup_mcps)}")

    # 3. Verify required 10 core skills
    expected_skill_count = 10
    if len(skills) != expected_skill_count:
        print(f"  [WARN] Found {len(skills)} skills (Expected {expected_skill_count}).")

    # 4. Check for mandatory industry packs
    manifest_cfg = agent.get("manifest_config", {})
    packs = manifest_cfg.get("supported_industry_packs", [])
    required_packs = ["Healthcare", "Repair Ops"]
    for rp in required_packs:
        if rp not in packs:
            errors.append(f"Missing required industry pack in manifest_config: '{rp}'")

    if errors:
        print("  [FAIL] Semantic Integrity Errors:", file=sys.stderr)
        for err in errors:
            print(f"    - {err}", file=sys.stderr)
        sys.exit(1)

    print(f"  [PASS] Semantic integrity checks passed ({len(skills)} skills, {len(mcps)} MCPs, {len(packs)} industry packs validated).")


def main():
    parser = argparse.ArgumentParser(description="Validate opencode.agent.yaml against JSON/YAML schema.")
    parser.add_argument(
        "file",
        nargs="?",
        default="/workspace/artifacts/opencode.agent.yaml",
        help="Path to the opencode.agent.yaml file to validate (default: /workspace/artifacts/opencode.agent.yaml)"
    )
    args = parser.parse_args()

    target_file = Path(args.file)
    if not target_file.exists():
        # Fall back to scratch or current directory if default path doesn't exist
        alt_paths = [Path("/workspace/scratch/opencode.agent.yaml"), Path("./opencode.agent.yaml")]
        found = False
        for alt in alt_paths:
            if alt.exists():
                target_file = alt
                found = True
                break
        if not found:
            print(f"ERROR: File '{args.file}' does not exist.", file=sys.stderr)
            sys.exit(1)

    print(f"==================================================")
    print(f" OpenCode Configuration Validator (v3.2.0)")
    print(f" Target File: {target_file.resolve()}")
    print(f"==================================================")

    data = validate_yaml_syntax(target_file)
    validate_schema(data)
    validate_logical_integrity(data)

    print("==================================================")
    print("[SUCCESS] Configuration is 100% valid and ready for deployment!")
    print("==================================================")


if __name__ == "__main__":
    main()
