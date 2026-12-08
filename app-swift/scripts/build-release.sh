#!/bin/bash
# r3mac Learner Hub - Release Build Script
# Builds release binary, creates .app bundle, signs, and packages .dmg
# Usage: ./scripts/build-release.sh [--notarize]
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/.build"
RELEASE_DIR="$BUILD_DIR/release"
APP_NAME="R3macLearnerHub"
APP_BUNDLE="$RELEASE_DIR/$APP_NAME.app"
DMG_NAME="R3macLearnerHub-1.0.0-Universal.dmg"
DMG_PATH="$RELEASE_DIR/$DMG_NAME"
RESOURCES_DIR="$PROJECT_DIR/Sources/R3macLearnerHub/Resources"

# Go engine binary path — CI builds to /tmp, local builds may stage to Resources
ENGINE_BIN="${R3MAC_ENGINE_BIN:-""}"
if [[ -z "$ENGINE_BIN" ]]; then
    if [[ -f "$RESOURCES_DIR/r3mac-engine" ]]; then
        ENGINE_BIN="$RESOURCES_DIR/r3mac-engine"
    elif [[ -f "/tmp/r3mac-engine" ]]; then
        ENGINE_BIN="/tmp/r3mac-engine"
    elif [[ -f "/tmp/r3mac-engine-universal" ]]; then
        ENGINE_BIN="/tmp/r3mac-engine-universal"
    else
        echo "❌ No Go engine binary found. Set R3MAC_ENGINE_BIN or place at $RESOURCES_DIR/r3mac-engine"
        exit 1
    fi
fi

# Parse arguments
NOTARIZE=false
for arg in "$@"; do
    case "$arg" in
        --notarize) NOTARIZE=true ;;
        --help)
            echo "Usage: $0 [--notarize]"
            echo "  --notarize    Attempt notarization (requires APPLE_ID and APPLE_ID_PASSWORD env vars)"
            exit 0
            ;;
        *) echo "Unknown option: $arg"; exit 1 ;;
    esac
done

echo "⬡ r3mac Learner Hub - Release Build v1.0.0"
echo "=============================================="
echo ""

# Step 1: Release build
echo "📦 Building release binary..."
swift build -c release
echo "   ✅ Build complete"

# Step 2: Create .app bundle structure
echo ""
echo "📱 Creating .app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy the Swift executable
cp "$RELEASE_DIR/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Copy the Go engine binary into Resources (from CI build or local staging)
cp "$ENGINE_BIN" "$APP_BUNDLE/Contents/Resources/r3mac-engine"
chmod +x "$APP_BUNDLE/Contents/Resources/r3mac-engine"

# Create Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>com.r3mac.learner-hub</string>
    <key>CFBundleName</key>
    <string>r3mac Learner Hub</string>
    <key>CFBundleVersion</key>
    <string>1.0.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleIconFile</key>
    <string></string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

echo "   ✅ App bundle created at $APP_BUNDLE"

# Step 3: Code sign (ad-hoc if no signing identity available)
echo ""
echo "🔐 Code signing..."

SIGNING_IDENTITY=""
if security find-identity -v -p codesigning 2>/dev/null | grep -q "Developer ID Application"; then
    SIGNING_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | grep "Developer ID Application" | head -1 | sed -n 's/.*"\(.*\)"/\1/p')
    echo "   Using signing identity: $SIGNING_IDENTITY"
else
    echo "   ⚠️  No Developer ID found — using ad-hoc signature"
    SIGNING_IDENTITY="-"
fi

# Sign the Go engine binary first (it's inside the bundle)
codesign --force --sign "$SIGNING_IDENTITY" "$APP_BUNDLE/Contents/Resources/r3mac-engine" 2>&1 || true

# Sign the app bundle
codesign --force --deep --sign "$SIGNING_IDENTITY" \
    --options runtime \
    "$APP_BUNDLE" 2>&1 || true

# Verify signature
if codesign --verify --deep --strict "$APP_BUNDLE" 2>&1; then
    echo "   ✅ Code signature valid"
else
    echo "   ⚠️  Code signature verification failed (expected with ad-hoc)"
fi

# Step 4: Notarize (optional, requires Apple ID)
if [ "$NOTARIZE" = true ]; then
    echo ""
    echo "🔏 Notarizing..."

    if [ -z "${APPLE_ID:-}" ] || [ -z "${APPLE_ID_PASSWORD:-}" ]; then
        echo "   ⚠️  APPLE_ID or APPLE_ID_PASSWORD not set — skipping notarization"
        echo "      Set APPLE_ID and APPLE_ID_PASSWORD environment variables to notarize"
    else
        # First create .dmg for notarization
        echo "   Creating .dmg for notarization..."
        hdiutil create -srcfolder "$APP_BUNDLE" -volname "R3macLearnerHub" \
            -ov -format UDZO "$DMG_PATH" > /dev/null 2>&1 || true

        if [ -f "$DMG_PATH" ]; then
            xcrun notarytool submit "$DMG_PATH" \
                --apple-id "$APPLE_ID" \
                --password "$APPLE_ID_PASSWORD" \
                --team-id "${APPLE_TEAM_ID:-}" \
                --wait 2>&1 || true

            if xcrun notarytool info "$DMG_PATH" --apple-id "$APPLE_ID" --password "$APPLE_ID_PASSWORD" 2>/dev/null | grep -q "Accepted"; then
                echo "   ✅ Notarization accepted"
                xcrun stapler staple "$APP_BUNDLE" 2>&1 || true
            else
                echo "   ⚠️  Notarization not yet accepted or failed"
            fi
        else
            echo "   ⚠️  Could not create .dmg for notarization"
        fi
    fi
fi

# Step 5: Create .dmg
echo ""
echo "💿 Creating .dmg..."
if [ -f "$DMG_PATH" ]; then
    echo "   .dmg already exists from notarization step"
else
    hdiutil create -srcfolder "$APP_BUNDLE" -volname "R3macLearnerHub" \
        -ov -format UDZO "$DMG_PATH"
fi

echo "   ✅ Disk image created at $DMG_PATH"
ls -lh "$DMG_PATH"

# Step 6: Summary
echo ""
echo "=============================================="
echo "✅ Release build complete!"
echo ""
echo "   App bundle:   $APP_BUNDLE"
echo "   Disk image:   $DMG_PATH"
echo "   Engine binary: $APP_BUNDLE/Contents/Resources/r3mac-engine"
echo ""
echo "   To install: Mount the .dmg and drag R3macLearnerHub.app to /Applications"
echo ""
echo "   To notarize: APPLE_ID=your@email.com APPLE_ID_PASSWORD=your-password $0 --notarize"
