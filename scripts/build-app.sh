#!/usr/bin/env bash
# Builds MenuGrid.app into ./build.
# Set CODESIGN_IDENTITY to a certificate name (for example "Apple Development: you@example.com")
# so macOS keeps your Accessibility / Screen Recording grants between rebuilds.
# Without it the app is signed ad hoc, and macOS may ask for permissions again after each rebuild.
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
swift build -c "$CONFIG"
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="build/MenuGrid.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/MenuGrid" "$APP/Contents/MacOS/MenuGrid"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

codesign --force --sign "${CODESIGN_IDENTITY:--}" "$APP"

echo "Built $APP"
echo "Run it with: open $APP"
