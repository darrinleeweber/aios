---
name: r3mac-macos-release
description: Build the Go engine for both architectures, stage it into the Swift app resources, package and sign the app, and verify the resulting DMG and deployment target.
---

# r3mac macOS Release Skill

Owns SwiftUI app packaging, Go binary staging, code signing, notarization, and DMG output.

## Release Build Steps

### 1. Build Go engine (universal binary)

```bash
cd engine-go
CGO_ENABLED=0 GOOS=darwin GOARCH=amd64 go build -ldflags="-s -w" -o /tmp/r3mac-engine-amd64 ./...
CGO_ENABLED=0 GOOS=darwin GOARCH=arm64 go build -ldflags="-s -w" -o /tmp/r3mac-engine-arm64 ./...
lipo -create -output /tmp/r3mac-engine /tmp/r3mac-engine-amd64 /tmp/r3mac-engine-arm64
lipo -info /tmp/r3mac-engine
```

### 2. Stage engine into Swift app resources

```bash
mkdir -p app-swift/Sources/R3macLearnerHub/Resources
cp /tmp/r3mac-engine app-swift/Sources/R3macLearnerHub/Resources/r3mac-engine
chmod +x app-swift/Sources/R3macLearnerHub/Resources/r3mac-engine
```

### 3. Build release bundle

```bash
cd app-swift
./scripts/build-release.sh
# or with notarization:
APPLE_ID=your@email.com APPLE_ID_PASSWORD=your-password ./scripts/build-release.sh --notarize
```

### 4. Verify output

```bash
# Check DMG exists
ls -lh app-swift/.build/release/R3macLearnerHub-1.0.0-Universal.dmg

# Check deployment target in Info.plist (should be 13.0)
/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" app-swift/.build/release/R3macLearnerHub.app/Contents/Info.plist

# Verify code signature
codesign --verify --deep --strict app-swift/.build/release/R3macLearnerHub.app

# Verify engine binary is inside bundle
ls -lh app-swift/.build/release/R3macLearnerHub.app/Contents/Resources/r3mac-engine
```

## CI Integration

The `.github/workflows/build.yml` workflow:
- Builds universal Go binary to `/tmp/r3mac-engine`
- Passes `R3MAC_ENGINE_BIN=/tmp/r3mac-engine` to `build-release.sh`
- Uploads DMG and app bundle as release artifacts

## Requirements

| Item | Value |
|------|-------|
| Swift package minimum | macOS 13 |
| Info.plist `LSMinimumSystemVersion` | 13.0 |
| Go engine architectures | amd64 + arm64 (universal via lipo) |
| Code signing | Ad-hoc (local) or Developer ID (CI) |
| Notarization | Optional, requires APPLE_ID + APPLE_ID_PASSWORD |

## Before Completing

- [ ] Go engine builds for both amd64 and arm64
- [ ] Universal binary passes `lipo -info`
- [ ] `swift build -c release` succeeds
- [ ] `build-release.sh` produces `.app` and `.dmg`
- [ ] Deployment target is 13.0 (not 10.13)
- [ ] Engine binary is inside `.app/Contents/Resources/`
- [ ] Code signature verifies (or ad-hoc is expected)
