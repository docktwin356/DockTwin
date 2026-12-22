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
    if launchctl print "$domain/$label" >/dev/null 2>&1; then
      echo "The update job is still loaded and can run until you log out. After that, daily updates are off." >&2
      exit 1
    fi
    echo "Daily updates are off."
    exit 0 ;;
  enable|check) ;;
  *) echo "Usage: $0 enable|disable|check" >&2; exit 2 ;;
esac
brew=$(command -v brew || true)
case "$brew" in
  /opt/homebrew/bin/brew|/usr/local/bin/brew) ;;
  "") echo "Homebrew was not found." >&2; exit 1 ;;
  *) echo "Unsupported Homebrew location: $brew" >&2; exit 1 ;;
esac
installed=$("$brew" list --cask --versions docktwin 2>/dev/null || true)
case "$installed" in
  "docktwin "*) ;;
  *) echo "Install DockTwin with Homebrew first." >&2; exit 1 ;;
esac
if [[ "$1" == check ]]; then
  # brew exits with 1 both for "update available" and for errors; only the first prints the cask.
  status=0
  outdated=$("$brew" outdated --cask --verbose docktwin) || status=$?
  if [[ -n "$outdated" ]]; then
    echo "Update available: $outdated"
  elif [[ "$status" == 0 ]]; then
    echo "Up to date: $installed"
  else
    exit "$status"
  fi
  exit 0
fi
mkdir -p "$HOME/Library/LaunchAgents"
# A fixed time instead of an interval: an interval starts over at every login, so on a Mac that is
# shut down each day it would never be reached. If the Mac sleeps at noon, the job runs on wake.
# Written next to the old file first: a full disk or a broken file must not replace a working job.
trap 'rm -f "$file.new"' EXIT
cat > "$file.new" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$label</string>
<key>ProgramArguments</key><array>
<string>$brew</string><string>upgrade</string><string>--cask</string>
<string>docktwin356/tap/docktwin</string></array>
<key>StartCalendarInterval</key><dict>
<key>Hour</key><integer>12</integer><key>Minute</key><integer>0</integer></dict>
<key>ProcessType</key><string>Background</string>
</dict></plist>
PLIST
plutil -lint "$file.new" >/dev/null
mv "$file.new" "$file"
launchctl bootout "$domain/$label" 2>/dev/null || true
# bootout may still be finishing, then bootstrap fails for a moment.
for try in 1 2 3 4 5; do
  if launchctl bootstrap "$domain" "$file" 2>/dev/null; then
    echo "Daily updates are on (12:00)."
    exit 0
  fi
  [[ "$try" == 5 ]] || sleep 1
done
rm -f "$file"
echo "launchd did not accept the update job." >&2
exit 1
