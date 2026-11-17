# AGENTS.md — r3mac Learner Hub (v3.1.0)

## Project Overview
Native macOS client (Swift) + local grading/manifest engine (Go) for the **r3mac Learner Hub** on iMac/Mac systems.

## Directory Layout
- `AGENTS.md`: Project rules and build/test commands for OpenCode.
- `opencode.json`: OpenCode configuration and safe defaults.
- `scripts/r3mac_manifest.json`: v3.1.0 manifest defining machine grades (`A+` to `C`), base values, model/engine mappings (`arm64` MLX vs `x86_64` llama.cpp vs `agency_server_ai` fallback), and tier unlocks.
- `scripts/install_script.sh`: macOS REVIVE profile and local AI engine setup script.
- `ui/r3mac-all-in-one.html`: Prototype dashboard (Home, Check, Billing views).
- `tauri.conf.json`: Legacy Tauri bundle reference (keep paths aligned or migrate settings into `app-swift/`).
- `engine-go/`: Go module for manifest loading, hardware/benchmark grading (`Pass`, `Lite`, `Fail`, `A+`–`C`), and repair/offline cache logic.
- `app-swift/`: Native macOS SwiftUI client that invokes the `engine-go` CLI/service.

## Commands
- Validate shell script: `bash -n scripts/install_script.sh`
- Run Go tests: `cd engine-go && go test ./...`
- Build Swift app: `cd app-swift && swift build`

## Conventions & Rules
- Work in small, vertical slices (Plan first, then Build).
- Keep `scripts/r3mac_manifest.json` as the single source of truth for grading rules, model IDs, and tier unlocks.
- Official software sources only; never add unverified downloads or cracked installers.
- Always run `go test ./...` and `bash -n scripts/install_script.sh` after modifying Go or shell files.
