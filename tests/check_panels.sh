#!/bin/bash
# Render the preview panel off-screen, without launching or touching the user's Dock.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sed '/^app.delegate = controller/,$d; s/win.orderFrontRegardless()/\/\/ offscreen/' Sources/DockTwin.swift > "$tmp/main.swift"
cat >> "$tmp/main.swift" <<'SWIFT'
guard let s = NSScreen.screens.first, let id = controller.displayID(of: s),
      let key = controller.uuid(id) else { exit(77) }
controller.panel = DockPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
controller.entries = [Entry(trashSpec)]
controller.compactScreens = [(s,id)]
for side in [0,1,2] {
    UserDefaults.standard.register(defaults: ["edge." + key: side, "size." + key: 48])
    controller.compactRefresh()
    let p = controller.compactPanels[id]!
    assert(p.contentView?.subviews.count == 1)
    assert(s.visibleFrame.contains(p.frame))
    if side == 1 { assert(p.frame.minX == s.visibleFrame.minX + 4) }
    if side == 2 { assert(p.frame.maxX == s.visibleFrame.maxX - 4) }
}
controller.compactScreens = []
controller.compactRefresh()
assert(controller.compactPanels.isEmpty)
print("Panel placement and disconnection OK")
SWIFT
swiftc -swift-version 5 "$tmp/main.swift" -o "$tmp/check"
"$tmp/check"
