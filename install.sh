#!/bin/bash
# DockTwin installer – downloads the latest release into /Applications and opens it.
#   curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/install.sh | bash
set -euo pipefail

REPO="docktwin356/DockTwin"
URL="https://github.com/$REPO/releases/latest/download/DockTwin.zip"
DEST="/Applications"
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"

if [ "$(uname)" != "Darwin" ]; then echo "DockTwin runs on macOS only."; exit 1; fi
MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
if [ "$MAJOR" -lt 14 ]; then echo "DockTwin needs macOS 14 (Sonoma) or later."; exit 1; fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Downloading DockTwin …"
curl -fL --progress-bar "$URL" -o "$TMP/DockTwin.zip"
ditto -x -k "$TMP/DockTwin.zip" "$TMP"

if pgrep -x DockTwin >/dev/null; then
  echo "Quitting the running DockTwin …"
  osascript -e 'quit app "DockTwin"' >/dev/null 2>&1 || pkill -x DockTwin || true
  sleep 1
fi

rm -rf "$DEST/DockTwin.app"
mv "$TMP/DockTwin.app" "$DEST/DockTwin.app"
xattr -dr com.apple.quarantine "$DEST/DockTwin.app" 2>/dev/null || true

echo "Installed to $DEST/DockTwin.app"
open "$DEST/DockTwin.app"
echo "Done. Look for the DockTwin icon in your menu bar."
echo "Tip: allow DockTwin under System Settings → Privacy & Security → Accessibility for an exact copy of your Dock."
