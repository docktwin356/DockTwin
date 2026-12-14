#!/bin/bash
# Removes DockTwin, its settings and its log.
#   curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/uninstall.sh | bash
set -u
osascript -e 'quit app "DockTwin"' >/dev/null 2>&1 || pkill -x DockTwin || true
sleep 1
for d in /Applications "$HOME/Applications"; do rm -rf "$d/DockTwin.app"; done
defaults delete io.github.docktwin356 >/dev/null 2>&1 || true
rm -f "$HOME/Library/Logs/DockTwin.log"
echo "DockTwin removed."
echo "You can also remove it from System Settings → Privacy & Security → Accessibility (select it, then press −)."
