#!/usr/bin/env bash
# Builds YouTubeFloat.app and wraps it in a drag-to-Applications disk image.
set -euo pipefail

APP_NAME="YouTubeFloat"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/$APP_NAME.app"
DMG="$ROOT/$APP_NAME.dmg"
STAGE="$ROOT/.build/dmg"

"$ROOT/scripts/bundle.sh"

rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

# A short README in the image, since the app is not notarized by Apple.
cat > "$STAGE/Read me first.txt" <<'TXT'
YouTubeFloat
============

1. Drag YouTubeFloat to the Applications folder beside it.
2. The app is NOT notarized by Apple, so the first launch is blocked.
   Right-click (or Control-click) YouTubeFloat in Applications, choose Open,
   then click Open in the dialog. You only need to do this once.
   Alternatively: System Settings > Privacy & Security > "Open Anyway".

The player window appears bottom-right and stays visible when you swipe between
desktops or into full-screen apps. Use the play icon in the menu bar to open a
video, change opacity, or sign in to YouTube.

Source: https://github.com/MozeeB/YouTubeFloat
TXT

hdiutil create -quiet \
  -volname "$APP_NAME" \
  -srcfolder "$STAGE" \
  -ov -format UDZO \
  "$DMG"

rm -rf "$STAGE"
echo "Built $DMG ($(du -h "$DMG" | cut -f1))"
