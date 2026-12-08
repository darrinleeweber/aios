---
name: r3mac-contract-validation
description: Validate manifest schema and cross-check tier IDs, model mappings, grades, prices, and expected JSON fields across Go, Swift, API, and UI.
---

# r3mac Contract Validation Skill

When modifying `scripts/r3mac_manifest.json` or any code that consumes it:

## Validation Steps

1. **Validate manifest against JSON schema**
   ```bash
   # Install ajv-cli if needed: npm install -g ajv-cli
   ajv validate -s scripts/r3mac_manifest.schema.json -d scripts/r3mac_manifest.json
   ```

2. **Regenerate language bindings**
   ```bash
   python3 scripts/generate_manifest_bindings.py
   ```

3. **Verify Go engine still parses manifest**
   ```bash
   cd engine-go && go test -v ./...
   go run . check --manifest ../scripts/r3mac_manifest.json --ram 16 --disk 50 --tokens 15
   ```

4. **Verify Swift app compiles with generated bindings**
   ```bash
   cd app-swift && swift build
   ```

5. **Verify TypeScript bindings are valid**
   ```bash
   # Check ui/r3mac-manifest.ts is syntactically valid TS
   npx tsc --noEmit ui/r3mac-manifest.ts 2>&1 || true
   ```

## Cross-Language Consistency Checks

| Field | Manifest (source) | Go (engine-go/main.go) | Swift (Models.swift + ManifestGenerated.swift) | TypeScript (ui/r3mac-manifest.ts) | HTML (ui/r3mac-all-in-one.html) |
|-------|-------------------|------------------------|-----------------------------------------------|-----------------------------------|----------------------------------|
| Tiers | `tiers.*` | `Manifest.Tiers` | `ManifestGenerated.tiers` | `MANIFEST.tiers` | Hardcoded tier data |
| Apps | `apps[*].id` | `Manifest.Apps` | `ManifestGenerated.apps` | `MANIFEST.apps` | Hardcoded app tiles |
| Models | `models.*` | `Manifest.Models` | `ManifestGenerated.models` | `MANIFEST.models` | Hardcoded model specs |
| Grades | `grading_rules.machine_grades` | `Manifest.GradingRules.MachineGrades` | `ManifestGenerated.gradingRules` | `MANIFEST.gradingRules` | Hardcoded grades |
| Base values ZAR | `grading_rules.base_values_zar` | `Manifest.GradingRules.BaseValuesZAR` | `ManifestGenerated.gradingRules` | `MANIFEST.gradingRules` | Hardcoded prices |

**Rule**: If a value appears in more than one place, the manifest wins. Update the manifest first, then regenerate all bindings.

## Before Completing

- [ ] Manifest validates against `scripts/r3mac_manifest.schema.json`
- [ ] `python3 scripts/generate_manifest_bindings.py` runs without error
- [ ] `cd engine-go && go test -v ./...` passes
- [ ] `cd app-swift && swift build` succeeds
- [ ] `bash -n scripts/install_script.sh` passes
