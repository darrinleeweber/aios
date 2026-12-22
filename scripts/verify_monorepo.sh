#!/usr/bin/env bash
set -e

# ==============================================================================
# r3mac AIOS Monorepo Verification Suite
# Aligned with OPENCODE.md v3.2.0 §7 & Skill r3mac.ci.verify
# ==============================================================================

MONOREPO_ROOT="${MONOREPO_ROOT:-/Volumes/2TB_NVMe/r3mac/AIOS}"
export PATH="/usr/local/go/bin:/usr/local/bin:$PATH"

echo "======================================================================"
echo " 🚀 Executing r3mac AIOS Monorepo Verification Gate"
echo " Root: ${MONOREPO_ROOT}"
echo " Timestamp: $(date -u +'%Y-%m-%dT%H:%M:%SZ')"
echo "======================================================================"

# 1. Go Engine Tests & Coverage
echo -e "\n[1/5] Verifying Go Engine (engine-go)..."
cd "${MONOREPO_ROOT}/engine-go"
go test -v -coverprofile=coverage.out -covermode=atomic ./...
go run . check --manifest ../scripts/r3mac_manifest.json
echo "  ✓ Go engine build and telemetry checks passed."

# 2. Swift App Unit Tests
echo -e "\n[2/5] Verifying SwiftUI Client (app-swift)..."
cd "${MONOREPO_ROOT}/app-swift"
swift test
echo "  ✓ Swift desktop app unit tests passed."

# 3. Control Plane API Type Check & Jest Coverage
echo -e "\n[3/5] Verifying Control Plane API (services/control-plane-api)..."
cd "${MONOREPO_ROOT}/services/control-plane-api"
npx tsc --noEmit
PAYSTACK_SECRET_KEY="${PAYSTACK_SECRET_KEY:-sk_test_ci_secret_key_1234567890}" npx jest --coverage
echo "  ✓ TypeScript compilation and API test coverage passed."

# 4. Manifest Code Bindings Sync
echo -e "\n[4/5] Regenerating Manifest Code Bindings (scripts)..."
cd "${MONOREPO_ROOT}/scripts"
python3 generate_manifest_bindings.py
echo "  ✓ Swift (ManifestGenerated.swift) and TS (r3mac-manifest.ts) in sync."

# 5. Universal macOS Build Verification
echo -e "\n[5/5] Compiling Universal macOS DMG Package..."
echo -e "\n[5/5] Building SwiftUI Release Bundle..."
cd "${MONOREPO_ROOT}/app-swift"
swift build -c release
echo "  ✓ SwiftUI Release build complete."
cd "${MONOREPO_ROOT}"
./scripts/build-release.sh
echo "  ✓ Release bundle verified."

echo -e "\n======================================================================"
echo " ✅ All Verification Gate Checks Passed (CI/CD Ready)"
echo "======================================================================"
