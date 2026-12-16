#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/build/DockDivider.app"
DIST="$ROOT/dist"
DMG="$DIST/DockDivider-v0.1.dmg"
STAGE=$(mktemp -d /tmp/dd_dmg_stage.XXXXXX)

echo "==> Staging DMG contents"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

echo "==> Creating DMG"
rm -f "$DMG"
hdiutil create -volname "DockDivider v0.1" \
  -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null

echo "==> Verifying DMG"
hdiutil verify "$DMG" >/dev/null && echo "hdiutil verify: OK"
hdiutil attach "$DMG" -nobrowse -noautoopen >/dev/null 2>&1 || true
sleep 1
echo "--- mounted contents ---"
ls -la /Volumes/DockDivider\ v0.1/ 2>/dev/null || ls -d /Volumes/DockDivider* 2>/dev/null
hdiutil detach /Volumes/DockDivider\ v0.1/ >/dev/null 2>&1 || true

echo "==> Done: $DMG"
ls -lh "$DMG"
