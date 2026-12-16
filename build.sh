#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/DockDivider"
BUILD="$ROOT/build"
APP="$BUILD/DockDivider.app"
CONTENTS="$APP/Contents"
MACOS="$CONTENTS/MacOS"
RES="$CONTENTS/Resources"

echo "==> Preparing bundle"
rm -rf "$APP"
mkdir -p "$MACOS" "$RES"

echo "==> Compiling Swift (arm64 + x86_64 universal)"
SWIFT_FILES=("$SRC/main.swift" "$SRC/AppDelegate.swift" "$SRC/PaletteView.swift" "$SRC/SeparatorFactory.swift" "$SRC/DockSpacer.swift")
xcrun swiftc -O -swift-version 5 \
  -target arm64-apple-macos13.0 "${SWIFT_FILES[@]}" -o "$MACOS/DockDivider_arm64"
xcrun swiftc -O -swift-version 5 \
  -target x86_64-apple-macos13.0 "${SWIFT_FILES[@]}" -o "$MACOS/DockDivider_x86_64"
lipo -create "$MACOS/DockDivider_arm64" "$MACOS/DockDivider_x86_64" -output "$MACOS/DockDivider"
rm -f "$MACOS/DockDivider_arm64" "$MACOS/DockDivider_x86_64"

echo "==> Copying resources"
cp "$SRC/Info.plist" "$CONTENTS/Info.plist"
cp "$SRC/Resources/AppIcon.icns" "$RES/AppIcon.icns"
cp "$SRC/Resources/separator_stub" "$RES/separator_stub"
mkdir -p "$RES/Separators"
cp "$SRC"/Resources/Separators/*.icns "$RES/Separators/"

echo "==> Ad-hoc code sign"
find "$APP" -name '._*' -delete 2>/dev/null || true
xattr -cr "$APP" 2>/dev/null || true
codesign -s - --force --deep "$APP"

echo "==> Done: $APP"
lipo -info "$MACOS/DockDivider"
codesign --verify --deep --strict "$APP" && echo "codesign verify: OK"
