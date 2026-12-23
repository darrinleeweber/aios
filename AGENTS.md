# AGENTS.md — r3mac Learner Hub (v3.2.0)

## Project Overview
Native macOS client (SwiftUI) + local hardware/manifest grading engine (Go) + unified HTML/Tauri prototype for **r3mac Learner Hub** on iMac/Mac systems.

## Directory Layout
- `AGENTS.md`: Project rules, UI conventions, and build/test commands for OpenCode.
- `opencode.json`: OpenCode configuration referencing `AGENTS.md` and local skills.
- `.opencode/skills/r3mac-manifest-sync/SKILL.md`: Project skill keeping `scripts/r3mac_manifest.json`, `engine-go`, `app-swift`, and `ui/` synchronized.
- `scripts/r3mac_manifest.json`: v3.2.0 single source of truth for machine grades (`A+`–`C`), base valuations, model/engine mappings (`arm64` MLX vs `x86_64` llama.cpp vs `agency-r3mac.node` Lite/Fail fallback), and tier unlock rules (`student`, `personal`, `business`, `agency`).
- `scripts/install_script.sh`: macOS REVIVE profile and engine installer (`mlx-lm` on `arm64`, `llama.cpp` on `x86_64`).
- `ui/r3mac-all-in-one.html`: Unified interactive prototype matching all 4 dashboard states (Home Dashboard + Tier Selector, Check Your Mac 3-step benchmark view, Lite Tier Server AI banner, Business Tier full grid + Admin Panel, and live telemetry footer).
- `engine-go/`: Working Go CLI & library (`main.go`, `main_test.go`) that parses `r3mac_manifest.json`, detects/accepts system hardware metrics, computes `Pass`/`Lite`/`Fail` and `A+`–`C` grades, and outputs JSON for SwiftUI and the web prototype.
- `app-swift/`: Native macOS SwiftUI package (`Package.swift` + modular SwiftUI views) matching the dark `#0B0F14` + cyan `#00F0FF` / amber `#F59E0B` aesthetic from the mockups.
- `tauri.conf.json`: Reference Tauri v3.2.0 bundle config.

## Commands
- Validate shell script: `bash -n scripts/install_script.sh`
- Run Go tests: `cd engine-go && go test -v ./...`
- Run Go check CLI: `cd engine-go && go run . check --manifest ../scripts/r3mac_manifest.json`
- Build SwiftUI app: `cd app-swift && swift build`

## Conventions & Rules
- Keep `scripts/r3mac_manifest.json` as the single source of truth for tiers, locked apps, pricing, model IDs, grading rules, `health_rules`, `repair_actions`, `mcp_servers`, and `agent_skills`.
- OpenCode MCP config (`opencode.json`) is generated from manifest `mcp_servers` via `scripts/setup_r3mac_env.sh`; do not hand-edit MCP entries independently.
- Two distinct MCP namespaces: `opencode.agent.yaml` `agent.mcps` = runtime/infrastructure bindings (11); `scripts/r3mac_manifest.json` `mcp_servers` = tier-gated agent capability catalog (5) driving `opencode.json`. They do not overlap by design.
- Every UI state must handle **Pass** (local MLX/llama.cpp), **Lite** (amber banner offloading AI to `agency-r3mac.node` / `http://192.168.1.101:11434`), and **Fail** cleanly.
- Official software sources only; never add unverified downloads or cracked installers.
- Always run `go test ./...` and `bash -n scripts/install_script.sh` after modifying Go or shell files.

## Code Review Workflow
- **Plannotator** (installed): `plannotator review [DIR]` for local changes, `plannotator review <PR_URL>` for PRs
- **GitHub CLI** (installed): `gh pr create` to open PRs, `gh auth login` to authenticate (requires `gh` CLI; install via `brew install gh` or download from https://github.com/cli/cli/releases)
- **CI**: `.github/workflows/build.yml` enforces Go coverage ≥ 80% and runs Paystack webhook tests
