# R3mac Learner Hub

R3mac Learner Hub (AIOS) is a macOS-first learning workstation that combines a native SwiftUI application, a Go hardware-grading engine, an interactive HTML prototype, a macOS installer, and a TypeScript control-plane API.

The project assesses a Mac, recommends a local or server-backed AI model, manages learner tiers and app access, and provides tools for study, writing, research, revision, and content generation.

> **Project status:** The native app and Go engine are implemented, the HTML dashboard is an interactive prototype, and the control-plane API currently includes a Paystack webhook implementation with some persistence work left as TODOs.

## Features

- Detects macOS architecture, RAM, disk capacity, macOS version, and Mac model
- Assigns PASS, LITE, or FAIL hardware grades
- Maps Apple Silicon to MLX and Intel Macs to llama.cpp
- Supports local AI and offload to the `agency-r3mac.node` server
- Provides Student, Personal, Business, and Agency tiers
- Includes a SwiftUI macOS interface for dashboards and learning tools
- Calculates ZAR equipment values from the shared manifest
- Includes POPIA consent presentation for server-AI study, research, and content features
- Packages the Swift app and Go engine as a macOS `.dmg`
- Provides a Paystack HMAC-SHA512 webhook handler for South African ZAR subscriptions

## Architecture

```text
scripts/r3mac_manifest.json
        │
        ├── engine-go/                    Hardware detection and grading CLI
        │       └── JSON check report
        │
        ├── app-swift/                    Native SwiftUI macOS application
        │       ├── R3macLearnerHub        UI and stores
        │       └── R3macModels            Shared Codable data models
        │
        ├── ui/                            Interactive HTML/CSS/JavaScript prototype
        ├── services/control-plane-api/    Express + TypeScript Paystack API
        └── scripts/install_script.sh      macOS engine/model installer and repair
```

The JSON manifest is intended to be the source of truth for:

- Machine-grade multipliers and base ZAR values
- PASS/LITE/FAIL model requirements
- Architecture-specific engine artifacts
- Subscription tiers and prices
- Unlocked learner applications
- Agency server endpoints

## Repository layout

```text
.github/workflows/                    macOS CI, tests, build, and release artifacts
.opencode/                             OpenCode configuration and project skills
app-swift/                             Swift Package Manager macOS application
engine-go/                             Go hardware engine and CLI
scripts/                               Shared manifest and macOS installer
services/control-plane-api/            Express/TypeScript Paystack control-plane API
ui/r3mac-all-in-one.html               Standalone dashboard prototype
AGENTS.md                              Repository-specific development instructions
opencode.json                          OpenCode instruction configuration
```

## Requirements

### macOS application

- macOS 13 or later
- Swift 5.9 toolchain or later
- Swift Package Manager
- Go 1.21 or later for building/running the engine

### Control-plane API

- Node.js 20 or later
- npm
- `PAYSTACK_SECRET_KEY` for webhook verification

### Optional installer requirements

- Apple Silicon: `mlx-lm`, installed through `pip3` when missing
- Intel: `llama.cpp`, installed through Homebrew when missing
- Internet access for downloading supported model artifacts

## Quick start

### Run the Go engine

```bash
cd engine-go
go test -v ./...
go run . check --manifest ../scripts/r3mac_manifest.json
```

Example hardware overrides:

```bash
go run . check --manifest ../scripts/r3mac_manifest.json --ram 32 --disk 100 --tokens 40
go run . check --manifest ../scripts/r3mac_manifest.json --ram 8 --disk 40 --tokens 9
```

### Build and test the Swift app

```bash
cd app-swift
swift build
swift test
```

### Open the HTML prototype

Open `ui/r3mac-all-in-one.html` directly in a browser. No build step is required.

### Run the control-plane API

```bash
cd services/control-plane-api
npm ci
export PAYSTACK_SECRET_KEY='your_test_secret'
npm test
npm run build
npm run dev
```

Never commit real Paystack secrets or credentials.

### Validate the installer

```bash
bash -n scripts/install_script.sh
./scripts/install_script.sh --help
```

The installer can install a model artifact with an optional URL:

```bash
./scripts/install_script.sh --model 'your-model-artifact' --url 'https://official-model-source.example/model'
```

Use only official, trusted model sources and review the script before running it with elevated privileges or in a production environment.

## Configuration

### Shared manifest

`scripts/r3mac_manifest.json` contains the canonical project configuration:

- Hardware thresholds
- Local model specifications
- Engine mappings
- Mac valuations
- Tier definitions
- Application catalog
- Agency server endpoint

When changing manifest fields, update the matching schemas and views in:

- `engine-go/main.go`
- `app-swift/Sources/R3macModels/Models.swift`
- `app-swift/Sources/R3macLearnerHub/ManifestStore.swift`
- `ui/r3mac-all-in-one.html`
- Any affected API contracts

The repository's `r3mac-manifest-sync` skill describes the cross-project synchronization requirements.

### Environment variables

| Variable | Used by | Purpose |
|---|---|---|
| `PAYSTACK_SECRET_KEY` | Control-plane API | HMAC-SHA512 webhook verification |
| `APPLE_ID` | macOS release script | Optional notarization |
| `APPLE_ID_PASSWORD` | macOS release script | Optional notarization |
| `APPLE_TEAM_ID` | macOS release script | Apple Developer team identifier |

## Hardware grading

The manifest maps recommended hardware states to the following tiers:

| Grade | Typical meaning |
|---|---|
| PASS | Meets local model requirements |
| LITE | Meets smaller-model requirements and uses server offload |
| FAIL | Does not meet local or Lite thresholds and uses server AI |

The exact thresholds are controlled by `scripts/r3mac_manifest.json`.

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

## Building a macOS release

```bash
cd app-swift
./scripts/build-release.sh
```

To request notarization, provide the required Apple credentials in the environment and run:

```bash
APPLE_ID='your-email@example.com' \
APPLE_ID_PASSWORD='app-specific-password' \
APPLE_TEAM_ID='your-team-id' \
./scripts/build-release.sh --notarize
```

Before producing a distributable release:

1. Build the Go engine for `arm64` and `amd64`.
2. Create the universal engine binary.
3. Stage it at `app-swift/Sources/R3macLearnerHub/Resources/r3mac-engine`.
4. Run Swift tests and the release script.
5. Code-sign and verify the `.app` bundle.
6. Notarize and staple the app or disk image as appropriate for distribution.

## Paystack and Capitec integration

The control-plane API contains a Paystack webhook handler that:

- Verifies `x-paystack-signature` using HMAC-SHA512
- Applies basic per-IP rate limiting
- Deduplicates events in memory
- Resolves subscription tiers from plan codes or metadata
- Handles charge and subscription event types

Before production use:

- Obtain merchant approval and live credentials from the payment provider
- Store secrets outside source control
- Replace in-memory event deduplication with Redis or a database
- Implement persistent subscription, entitlement, customer, and invoice records
- Validate plan codes and ZAR amounts against live provider configuration
- Configure reliable raw-body verification on Express
- Add idempotent database transactions and reconciliation
- Use a registered production domain and TLS
- Complete provider compliance, KYC/FICA, POPIA, webhook, refund, and dispute requirements
- Test sandbox-to-production cutover and settlement reporting

This implementation is not a substitute for payment-provider approval or compliance review. Capitec or PayGate access and technical requirements must be confirmed directly with the relevant provider; no Capitec integration is implemented here yet.

## Data and privacy

AI study, research, and content features should not process personal data before appropriate consent. The UI includes POPIA consent prompts for server-AI actions, but production readiness also requires:

- Explicit purpose and processing disclosures
- Clear opt-in and opt-out controls
- Consent recording and audit trails
- Data minimization and retention policies
- Secure local storage and server communication
- Encryption, access controls, and deletion workflows
- A privacy notice and incident-response process

## Known limitations

- The HTML dashboard duplicates some manifest and pricing data
- The Go quiz, content, and insight commands currently use simplified generated output
- Paystack subscription persistence and renewal logic are marked TODO
- In-memory webhook deduplication does not survive restarts or scale across instances
- Installer behavior needs expanded integration and download-verification tests
- Release packaging assumes specific local resource and binary layout
- The README should not be treated as proof of payment-provider or regulatory approval

## Contributing

1. Read `AGENTS.md` for repository conventions.
2. Keep `scripts/r3mac_manifest.json` synchronized across Go, Swift, HTML, and API contracts.
3. Add tests with changes to grading, installer behavior, webhook handling, or UI state.
4. Run Go, Swift, Node, and shell validation before opening a pull request.
5. Do not add unverified, unofficial, or compromised software installers or model sources.

## License

MIT License. See [`LICENSE`](LICENSE).
