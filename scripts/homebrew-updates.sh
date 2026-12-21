#!/bin/bash
# Optional daily updates for an existing Homebrew installation only.
set -euo pipefail
label=io.github.docktwin356.brew-update
file="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
case "${1:-}" in
  disable)
    launchctl bootout "$domain/$label" 2>/dev/null || true
    rm -f "$file"
    exit 0 ;;
  enable|check) ;;
  *) echo "Usage: $0 enable|disable|check" >&2; exit 2 ;;
esac
brew=$(command -v brew)
case "$brew" in /opt/homebrew/bin/brew|/usr/local/bin/brew) ;; *) exit 1 ;; esac
"$brew" list --cask --versions docktwin | grep -q '^docktwin ' || {
  echo "Install DockTwin with Homebrew first." >&2; exit 1;
}
if [[ "$1" == check ]]; then
  exec "$brew" outdated --cask docktwin
fi
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$file" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Label</key><string>$label</string>
<key>ProgramArguments</key><array>
<string>$brew</string><string>upgrade</string><string>--cask</string>
<string>docktwin356/tap/docktwin</string></array>
<key>StartInterval</key><integer>86400</integer>
<key>ProcessType</key><string>Background</string>
</dict></plist>
PLIST
plutil -lint "$file"
launchctl bootout "$domain/$label" 2>/dev/null || true
launchctl bootstrap "$domain" "$file"
