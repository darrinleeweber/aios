# r3mac-manifest-skill — Manifest-First Sync

## Purpose

Enforce manifest-first development for the r3mac Learner Hub. `scripts/r3mac_manifest.json` (v3.1.0) is the single source of truth for machine grading rules, model IDs, engine mappings, tier unlocks, and fallback endpoints. This skill ensures OpenCode always keeps Go structs and Swift Codable models in sync with the manifest, and runs mandatory verification checks before completing any edit.

## Domain Rules (Non-Negotiable)

### 1. Manifest as Source of Truth

- `scripts/r3mac_manifest.json` is the canonical definition of all grading rules, base values, model/engine mappings, and tier unlocks.
- When the manifest changes, matching Go structs in `engine-go/` and Swift Codable models in `app-swift/` MUST be updated to match.
- Never hardcode grading thresholds, model IDs, or tier names in code — read them from the manifest at runtime.

### 2. Hardware & Engine Rules

| Architecture | Engine | Models | Notes |
|--------------|--------|--------|-------|
| `arm64` (Apple Silicon) | mlx-lm | `mlx-community/Meta-Llama-3.1-8B-Instruct-4bit` (pass), `mlx-community/Llama-3.2-3B-Instruct-4bit` (lite) | Native MLX |
| `x86_64` (Intel) | llama.cpp | `Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf` (pass), `Llama-3.2-3B-Instruct-Q4_K_M.gguf` (lite) | llama.cpp GGUF |
| Any (fail tier) | agency_server_ai | Fallback endpoint `http://192.168.1.101:11434` | Offline/cloud fallback |

- Engine tier resolution: pass (≥16GB RAM AND ≥15 tok/s) → lite (≥8GB RAM AND ≥8 tok/s) → fail (fallback to agency_server_ai).
- When tier is `fail`, `EngineModel` is empty and `FallbackEndpoint` is set to `http://192.168.1.101:11434`.

### 3. Machine Grading (A+ → C)

| Grade | Multiplier | Criteria |
|-------|-----------|----------|
| A+ | 1.1 | Native Sequoia, SSD Health >95%, No cosmetic wear |
| A | 1.0 | Native or OCLP Sequoia, SSD Health >80%, Minor-or-better wear |
| B | 0.8 | Functional, Battery cycles >500 |
| C | 0.5 | Needs repair / project grade (default) |

- `NeedsRepair == true` or `Functional == false` → Grade C, regardless of other stats.
- SSD thresholds are strict greater-than (`>95`, `>80`), not greater-than-or-equal.

### 4. Tier Unlocks

| Tier | Tiles Unlocked | Upgrade Path |
|------|---------------|--------------|
| student | study, write, research, revise, create, ai_engine | personal |
| personal | student + gimp, krita, workflows | business |
| business | personal + zoho, crm_sync | agency |

- The "agency" tier is referenced as an upgrade path but is NOT defined in the manifest — treat as a future/planned tier, not a current unlock target.

## Workflow Requirements

### Before Any Code Change

1. Read `scripts/r3mac_manifest.json` to understand current rules.
2. Plan the change: does it affect manifest, Go structs, or Swift models?

### After Any Code Change

**Mandatory checks — do not mark complete until all pass:**

1. `cd engine-go && go build ./...` — must compile cleanly
2. `cd engine-go && go test ./...` — all tests must pass
3. `bash -n scripts/install_script.sh` — shell syntax must be valid

### If Manifest Changes

1. Update `engine-go/manifest.go` Go structs to match new JSON fields.
2. Update `app-swift/` Swift Codable models to match new JSON fields.
3. Re-run all mandatory checks above.
4. Verify `go test ./...` still passes (tests reference the manifest at `../scripts/r3mac_manifest.json`).

## Files in Scope

| File | Responsibility |
|------|---------------|
| `scripts/r3mac_manifest.json` | v3.1.0 manifest — single source of truth (DO NOT hand-edit without skill review) |
| `engine-go/manifest.go` | Go `Manifest` struct + `LoadManifest` + `BaseValue` + `MachineGradeDef` |
| `engine-go/grade.go` | `MachineSpec`, `GradeResult`, `EvaluateMachineGrade`, `EvaluateEngineTier`, `ResolveEngine`, `Evaluate` |
| `engine-go/cli.go` | CLI flag parsing + JSON output |
| `app-swift/` | SwiftUI client (placeholder — add Codable models matching manifest) |
| `scripts/install_script.sh` | macOS REVIVE profile setup |

## Verification Checklist

- [ ] Manifest parses as v3.1.0
- [ ] All machine grades A+–C evaluable with correct multipliers
- [ ] Pass/Lite/Fail engine tier resolution correct for RAM/token thresholds
- [ ] arm64 → mlx-lm model mapping correct
- [ ] x86_64 → llama.cpp GGUF mapping correct
- [ ] Fail tier → `http://192.168.1.101:11434` fallback endpoint, empty model
- [ ] `go build ./...` clean
- [ ] `go test ./...` all pass
- [ ] `bash -n scripts/install_script.sh` valid
