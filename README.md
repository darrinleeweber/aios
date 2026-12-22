# r3mac Learner Hub

Native macOS client (SwiftUI) + local hardware/manifest grading engine (Go) + unified HTML/Tauri prototype for **r3mac Learner Hub** on iMac/Mac systems.

Assess Mac hardware, recommend local or server-backed AI, and provide a tiered learning workstation (Student / Personal / Business / Agency).

## Project Layout

| Path | Purpose |
|------|---------|
| `AGENTS.md` | Project rules, UI conventions, build/test commands |
| `scripts/r3mac_manifest.json` | Single source of truth: tiers, apps, models, grading rules |
| `scripts/r3mac_manifest.schema.json` | JSON schema for manifest validation |
| `scripts/generate_manifest_bindings.py` | Generates TypeScript + Swift bindings from manifest |
| `scripts/install_script.sh` | macOS REVIVE profile and engine installer |
| `engine-go/` | Go CLI: hardware detection, manifest evaluation, grading |
| `app-swift/` | Native SwiftUI macOS app |
| `services/control-plane-api/` | TypeScript/Express API (Paystack webhooks) |
| `ui/r3mac-all-in-one.html` | Unified HTML/Tauri prototype (dark dashboard) |
| `ui/landing-page.html` | Interactive showroom landing page (manifest-synced pricing) |
| `ui/r3mac-manifest.ts` | Auto-generated TypeScript manifest bindings |
| `ui/r3mac-manifest.js` | Auto-generated plain JS global for standalone HTML pages |
| `scripts/setup_r3mac_env.sh` | OpenCode MCP config provisioner (manifest-driven) |
| `.github/workflows/build.yml` | CI: Swift, Go, shell, API tests, release artifacts |

## Prerequisites

- macOS 13+ (SwiftUI target)
- [Swift 6.2+](https://swift.org/download/)
- [Go 1.21+](https://go.dev/dl/)
- [Node.js 20+](https://nodejs.org/) (for control-plane-api)
- Xcode Command Line Tools: `xcode-select --install`

## Quick Start

### 1. Clone

```bash
git clone https://github.com/darrinleeweber/aios.git
cd aios
```

### 2. Build & Test Go Engine

```bash
cd engine-go
go test -v ./...
go run . check --manifest ../scripts/r3mac_manifest.json --ram 16 --disk 50 --tokens 15
```

Example hardware overrides:

```bash
go run . check --manifest ../scripts/r3mac_manifest.json --ram 32 --disk 100 --tokens 40
go run . check --manifest ../scripts/r3mac_manifest.json --ram 8 --disk 40 --tokens 9
```

### 3. Build & Test SwiftUI App

```bash
cd app-swift
swift build
swift test
```

### 4. Validate Shell Script

```bash
bash -n scripts/install_script.sh
```

### 5. Run Control-Plane API Tests (Paystack Webhooks)

```bash
cd services/control-plane-api
npm ci
export PAYSTACK_SECRET_KEY='sk_test_ci_secret_key_1234567890'
npm test
npm run build
```

Never commit real Paystack secrets or credentials.

### 6. Generate Language Bindings from Manifest

After editing `scripts/r3mac_manifest.json`, regenerate TypeScript and Swift bindings:

```bash
python3 scripts/generate_manifest_bindings.py
```

This updates `ui/r3mac-manifest.ts`, `ui/r3mac-manifest.js`, and `app-swift/Sources/R3macModels/ManifestGenerated.swift`.

### 7. Provision OpenCode MCP Configuration

The canonical manifest's `mcp_servers` catalog drives OpenCode's MCP config (`opencode.json`):

```bash
./scripts/setup_r3mac_env.sh --dry-run   # preview
./scripts/setup_r3mac_env.sh             # write ~/.config/opencode/opencode.json (backs up existing)
./scripts/setup_r3mac_env.sh --install-deps  # opt-in Homebrew/Node install
```

The script uses OpenCode's current `mcp.servers` schema with `type: "local"` and `command` arrays. Your existing global config is backed up before writing.

**Two MCP namespaces (intentionally separate):**
- `opencode.agent.yaml` → `agent.mcps`: 11 runtime/infrastructure bindings for the orchestrator agent
- `scripts/r3mac_manifest.json` → `mcp_servers`: 5 tier-gated agent capability servers that generate `opencode.json`

## Release Build

```bash
cd app-swift
./scripts/build-release.sh
```

The script looks for the Go engine binary in this order:
1. `$R3MAC_ENGINE_BIN` environment variable
2. `Sources/R3macLearnerHub/Resources/r3mac-engine`
3. `/tmp/r3mac-engine`

For CI, set `R3MAC_ENGINE_BIN=/tmp/r3mac-engine` (the universal binary built by the workflow).

### Notarize (optional)

```bash
APPLE_ID=your@email.com APPLE_ID_PASSWORD=your-password ./scripts/build-release.sh --notarize
```

## Testing

Run the main verification suite from the repository root:

```bash
(cd engine-go && go test -v ./...)
(cd app-swift && swift test)
(cd services/control-plane-api && npm ci && npm test && npm run build)
bash -n scripts/install_script.sh
```

CI in `.github/workflows/build.yml` also:

- Builds Swift for macOS
- Builds universal Go binaries for Apple Silicon and Intel
- Tests the Express control-plane API
- Enforces Go and API coverage thresholds
- Creates an unsigned ad-hoc or signed/notarized macOS release bundle
- Uploads test coverage and release artifacts

## CI Enforcement

The GitHub Actions workflow (`.github/workflows/build.yml`) enforces:

- **Go test coverage ≥ 80%** — fails the build if below threshold
- **Paystack webhook tests** — valid/invalid signature, rate limit, idempotency
- **Swift build + tests** — macOS target
- **Shell syntax check** — `bash -n` on installer

## Architecture

- **Manifest-driven**: `scripts/r3mac_manifest.json` is the canonical source for tiers, apps, models, and grading. The HTML prototype, Swift app, and Go engine all read from it (directly or via generated bindings).
- **Three grading states**: PASS (local MLX/llama.cpp), LITE (Server AI offload to `agency-r3mac.node`), FAIL (server-only).
- **Four tiers**: Student → Personal → Business → Agency, each unlocking a subset of apps.

## Code Review Workflow

- **Plannotator** (installed): `plannotator review [DIR]` for local changes, `plannotator review <PR_URL>` for PRs
- **GitHub CLI** (installed): `~/bin/gh pr create` to open PRs, `~/bin/gh auth login` to authenticate
- **CI**: `.github/workflows/build.yml` enforces Go coverage ≥ 80% and runs Paystack webhook tests

## Contributing

1. Create a feature branch from `main`
2. Update `scripts/r3mac_manifest.json` first for any tier/app/model/grading change
3. Regenerate bindings: `python3 scripts/generate_manifest_bindings.py`
4. Run `go test ./...`, `swift build`, `bash -n scripts/install_script.sh`
5. Open a PR — CodeRabbit/Plannotator will review automatically

## License

MIT — see [LICENSE](LICENSE)
