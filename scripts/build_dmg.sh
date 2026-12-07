#!/bin/zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
APP_NAME="Micrometer Simulator"
BUILD_DIR="$PROJECT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
STAGE_DIR="$BUILD_DIR/dmg-stage"
DMG_NAME="Micrometer-Simulator-${VERSION}-arm64.dmg"
DMG_PATH="$BUILD_DIR/$DMG_NAME"
CHECKSUM_PATH="$BUILD_DIR/SHA256SUMS.txt"

# Build the .app bundle first (supports universal if BUILD_UNIVERSAL=1)
"$PROJECT_DIR/scripts/build_app.sh"

# Detect architecture(s) in the built binary
ARCHS="$(lipo -archs "$APP_BUNDLE/Contents/MacOS/MicrometerSimulator" 2>/dev/null || echo "arm64")"
if [[ "$ARCHS" == *"arm64"* && "$ARCHS" == *"x86_64"* ]]; then
    DMG_NAME="Micrometer-Simulator-${VERSION}-universal.dmg"
    DMG_PATH="$BUILD_DIR/$DMG_NAME"
fi

echo "==> Staging DMG contents..."
rm -rf "$STAGE_DIR" "$DMG_PATH"
mkdir -p "$STAGE_DIR"
cp -R "$APP_BUNDLE" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"

echo "==> Creating compressed disk image: $DMG_NAME"
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGE_DIR" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_PATH"

rm -rf "$STAGE_DIR"

echo "==> Computing SHA-256 checksum..."
(cd "$BUILD_DIR" && shasum -a 256 "$DMG_NAME" > "$CHECKSUM_PATH")
cat "$CHECKSUM_PATH"
echo "==> DMG ready: $DMG_PATH"
