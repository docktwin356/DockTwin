#!/bin/bash
# Render the preview panel off-screen, without launching or touching the user's Dock.
# Exit code 77 = skipped (no display). Set DOCKTWIN_SNAPSHOT=file.png to keep a picture of the bottom panel.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# No panel opens on the display, nothing beeps and nothing is written to the user's log: it only counts here.
sed '/^app.delegate = controller/,$d; s/if on { orderFrontRegardless() }/if on { timesShown += 1 }/; s/NSSound.beep()/beeps += 1/
s/^func log(_ s: String) {/var logged: [String] = []; func log(_ s: String) { logged.append(s) }; func fileLog(_ s: String) {/' \
    Sources/DockTwin.swift > "$tmp/main.swift"
cat >> "$tmp/main.swift" <<'SWIFT'
var timesShown = 0, beeps = 0
guard let s = NSScreen.screens.first, let id = controller.displayID(of: s),
      let key = uuid(id) else { exit(77) }
controller.panel = DockPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
let trash = Entry(trashSpec)
let finder = Entry(Spec(id: "app:com.apple.finder", kind: .app, url: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"),
                        bundleID: "com.apple.finder", title: "Finder", running: true, badge: "3"))
controller.entries = [finder, trash]
controller.compactScreens = [(s,id)]
controller.largeSize = 16                                  // the primary copy alone would only need small images
controller.compactPx = Int(48 * s.backingScaleFactor)
controller.entries.forEach { _ = controller.renderIcon($0) }
func buttons() -> [MirrorButton] { controller.compactPanels[id]!.contentView!.subviews.compactMap { $0 as? MirrorButton } }
for side in [0,1,2] {
    UserDefaults.standard.register(defaults: ["edge." + key: side, "size." + key: 48])
    controller.compactRefresh()
    let p = controller.compactPanels[id]!
    assert(buttons().map { $0.entry!.id } == [finder.id, trash.id])
    assert(p.animationBehavior == .none)                   // else macOS keeps a removed dock until the screen is unlocked
    assert(s.visibleFrame.contains(p.frame))
    if side == 1 { assert(p.frame.minX == s.visibleFrame.minX + 4) }
    if side == 2 { assert(p.frame.maxX == s.visibleFrame.maxX - 4) }
    if side != 0 { assert(buttons()[0].frame.minY > buttons()[1].frame.minY) }     // first item on top
    // The chosen size is the icon size, drawn with enough pixels to stay sharp.
    let icon = buttons()[0].image!
    assert(icon.size == NSSize(width: 48, height: 48))
    assert(icon.cgImage(forProposedRect: nil, context: nil, hints: nil)!.width >= Int(48 * s.backingScaleFactor))
    // A click on the badge reaches the icon below it.
    let badge = p.contentView!.subviews.first { $0 is MirrorBadge }!
    assert(p.contentView!.hitTest(NSPoint(x: badge.frame.midX, y: badge.frame.midY)) === buttons()[0])
    // Running apps get a dot on the side of the display edge, clear of the icon.
    let dots = p.contentView!.subviews.filter { $0 is MirrorDot }
    assert(dots.count == 1)
    let dot = dots[0].frame, first = buttons()[0].frame
    assert(p.contentView!.bounds.contains(dot) && !dot.intersects(first))
    switch side {
    case 1: assert(dot.maxX <= first.minX && dot.midY == first.midY)
    case 2: assert(dot.minX >= first.maxX && dot.midY == first.midY)
    default: assert(dot.maxY <= first.minY && dot.midX == first.midX)
    }
    // VoiceOver sees the buttons themselves (not their cells, which have no name and no menu) and no separate badge.
    let spoken = p.contentView!.accessibilityChildren()!.map { $0 as! NSAccessibilityProtocol }
    assert(spoken.map { $0.accessibilityLabel()! } == ["Finder, 3", trash.title])
    assert(spoken.allSatisfy { $0.accessibilityRole() == .button } && spoken[0] === buttons()[0])
    if side == 0, let file = ProcessInfo.processInfo.environment["DOCKTWIN_SNAPSHOT"] {
        let v = p.contentView!, rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
        v.cacheDisplay(in: v.bounds, to: rep)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    }
}
// A new panel appears on its own when nothing hides it.
controller.fullDisplays = []                               // whatever is in full screen on this Mac right now
controller.compactTick(mouse: NSPoint(x: s.frame.midX, y: s.frame.midY), now: 1)
assert(timesShown == 1 && !controller.compactPanels[id]!.ignoresMouseEvents)
// Moved by macOS while displays were plugged in or out: put back without rebuilding.
let panel = controller.compactPanels[id]!, home = panel.frame, content = panel.contentView
panel.setFrameOrigin(NSPoint(x: home.minX - 200, y: home.minY - 20))
controller.compactRefresh()
assert(panel.frame == home && panel.contentView === content)
// A new title updates the tooltip.
finder.title = "Files"
controller.compactRefresh()
assert(buttons()[0].toolTip == "Files")
// The dot follows the real Dock: app quit, or dots switched off.
finder.running = false
controller.compactRefresh()
assert(!panel.contentView!.subviews.contains { $0 is MirrorDot })
finder.running = true; controller.indicatorsPref = false
controller.compactRefresh()
assert(!panel.contentView!.subviews.contains { $0 is MirrorDot })
controller.indicatorsPref = true
controller.compactRefresh()

// Presses behave like in the real Dock. Nothing is opened here: the actions only count.
var opened: [NSEvent.ModifierFlags] = [], menus = 0
func event(_ type: NSEvent.EventType, _ at: NSPoint, _ mods: NSEvent.ModifierFlags = []) -> NSEvent {
    NSEvent.mouseEvent(with: type, location: at, modifierFlags: mods, timestamp: ProcessInfo.processInfo.systemUptime,
                       windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
}
func press(_ later: [NSEvent], _ mods: NSEvent.ModifierFlags = [], held: Bool = true) {
    let b = buttons()[0]
    b.onOpen = { opened.append($0) }
    b.onMenu = { menus += 1 }
    b.stillDown = { held }
    later.forEach { app.postEvent($0, atStart: false) }
    b.mouseDown(with: event(.leftMouseDown, on, mods))
}
let icon = buttons()[0]
let on = icon.convert(NSPoint(x: icon.bounds.midX, y: icon.bounds.midY), to: nil), off = NSPoint(x: on.x - 400, y: on.y)
press([event(.leftMouseUp, on, .command)])
assert(opened == [.command] && menus == 0)                        // released on the icon
press([event(.leftMouseDragged, off), event(.leftMouseUp, off)])
assert(opened.count == 1 && menus == 0)                           // released beside it
press([event(.leftMouseDragged, off), event(.leftMouseDragged, on), event(.leftMouseUp, on)])
assert(opened.count == 2 && menus == 0)                           // came back
press([])
assert(opened.count == 2 && menus == 1)                           // held
press([], held: false)
assert(opened.count == 2 && menus == 1)                           // the release got lost, for example with the display
let up = event(.leftMouseUp, on)
DispatchQueue.main.asyncAfter(deadline: .now() + holdDelay + 0.05) { app.postEvent(up, atStart: false) }
press([], held: false)
assert(opened.count == 3 && menus == 1)                           // released as the hold time ended, the event was still on its way
press([], .control)
assert(opened.count == 3 && menus == 2)
buttons()[0].rightMouseDown(with: event(.rightMouseDown, on))
assert(menus == 3)
assert(buttons()[0].accessibilityPerformPress() && opened.count == 4)      // VoiceOver
assert(buttons()[0].accessibilityPerformShowMenu() && menus == 4)
assert(buttons()[0].acceptsFirstMouse(for: nil))

// A new badge arrives while an icon is pressed or its menu is open: the panel waits, the click is not lost.
let before = panel.contentView
buttons()[0].onMenu = {
    finder.badge = "4"
    controller.compactRefresh()
    assert(panel.contentView === before && panel.busy)
}
buttons()[0].rightMouseDown(with: event(.rightMouseDown, on))
assert(!panel.busy)
controller.compactRefresh()
assert(panel.contentView !== before && buttons()[0].accessibilityLabel() == "Files, 4")

// Same menus as the main copy.
func titles(_ e: Entry) -> [String] { controller.buildMenu(for: e)?.items.map { $0.title } ?? [] }
assert(controller.buildMenu(for: Entry(sepSpec(1))) == nil)
assert(titles(trash).first == L("Open", "Öffnen"))
assert(titles(finder).contains(L("Show in Finder", "Im Finder zeigen")) && titles(finder).contains(L("Quit", "Beenden")))
assert(!titles(finder).contains(L("Remove from Dock", "Aus dem Dock entfernen")))

// Items that only appear with the Option key do not count for the place of the menu.
let quitMenu = controller.buildMenu(for: finder)!, trashMenu = controller.buildMenu(for: trash)!
assert(quitMenu.items.contains { $0.isAlternate } && visibleSize(quitMenu).height < quitMenu.size.height)
assert(visibleSize(trashMenu) == trashMenu.size)

// Picked from the menu, a window keeps the focus only if its app comes forward through the real Dock.
var events: [String] = []
controller.press = { events.append($0 == nil ? "nothing to press" : "Dock"); return $0 != nil }
controller.reopen = { _ in events.append("open") }
let nowhere = AXUIElementCreateSystemWide()                 // has no window to raise
controller.raise(nowhere, app: .current, minimized: false, dockItem: nowhere)
assert(events == ["Dock"])
controller.raise(nowhere, app: .current, minimized: false, dockItem: nil)
assert(events == ["Dock", "nothing to press", "open"])
controller.press = axPress; controller.reopen = openApp

// Files can be dropped on apps and the Trash only.
let folder = Entry(Spec(id: "dir:/tmp", kind: .folder, url: URL(fileURLWithPath: "/tmp"), bundleID: nil, title: "tmp", running: false, badge: nil))
assert(dropOperation(.app) == .generic && dropOperation(.trash) == .move)
assert(dropOperation(.folder) == [] && dropOperation(.minimized) == [])
assert(!controller.receive([URL(fileURLWithPath: "/tmp/x")], on: folder) && !controller.receive([], on: trash))
assert(!controller.receive([URL(fileURLWithPath: "/nonexistent/x")], on: trash))     // nothing moved: the file slides back
assert(logged == ["Move to Trash failed: NSCocoaErrorDomain 4"])                    // no file names in the log
let files = ["a", "b"].map { URL(fileURLWithPath: "/tmp/" + $0) }
func refuse(_ names: String) -> (URL) throws -> Void { { if names.contains($0.lastPathComponent) { throw CocoaError(.fileWriteNoPermission) } } }
assert(!controller.receive(files, on: trash, toTrash: refuse("ab")) && beeps == 0)
assert(controller.receive(files, on: trash, toTrash: refuse("a")) && beeps == 1)    // one stayed behind: say so
assert(controller.receive(files, on: trash, toTrash: refuse("")) && beeps == 1)
assert(buttons().allSatisfy { $0.registeredDraggedTypes.contains(.fileURL) })

// Full screen: only what covers a whole display counts, and only from real apps.
let desk = CGDisplayBounds(id), finderPid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.processIdentifier
func full(_ pid: pid_t, _ b: CGRect) -> Bool {
    fullscreenDisplays([SeenWindow(pid: pid, num: 1, bounds: b)], [(id, desk)], spaces: []) == [id]
}
if let pid = finderPid {
    assert(full(pid, desk) && !full(pid, desk.divided(atDistance: 60, from: .maxYEdge).remainder))
    assert(!full(ProcessInfo.processInfo.processIdentifier, desk))
}
assert(fullscreenDisplays([], [(id, desk)], spaces: [key]) == [id])       // below a camera notch, or two apps side by side
assert(fullscreenDisplays([], [(id, desk)], spaces: ["other"]).isEmpty)

// Hiding: away from the start without a flash, back at the edge, not while an icon is in use.
let edgeX = s.frame.maxX - 1, far = NSPoint(x: s.frame.midX, y: s.frame.midY), edge = NSPoint(x: edgeX, y: s.frame.midY)
let inside = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
assert(panel.side == 2)
controller.compactPanels.removeAll()
controller.autohidePref = true
controller.compactRefresh()
let hidden = controller.compactPanels[id]!
timesShown = 0
controller.compactTick(mouse: far, now: 100)
assert(timesShown == 0 && hidden.ignoresMouseEvents)
controller.compactTick(mouse: edge, now: 101); controller.compactTick(mouse: edge, now: 101.2)
assert(timesShown == 1 && !hidden.ignoresMouseEvents)
controller.compactTick(mouse: inside, now: 110); controller.compactTick(mouse: inside, now: 111)
assert(!hidden.ignoresMouseEvents)
hidden.busy = true
controller.compactTick(mouse: far, now: 112); controller.compactTick(mouse: far, now: 113)
assert(!hidden.ignoresMouseEvents)
hidden.busy = false
controller.compactTick(mouse: far, now: 114); controller.compactTick(mouse: far, now: 115)
assert(hidden.ignoresMouseEvents)
finder.badge = "5"
controller.compactRefresh()                                       // a new badge does not bring a hidden dock back
controller.compactTick(mouse: far, now: 116)
assert(timesShown == 1 && hidden.ignoresMouseEvents)
// Full screen on another display changes nothing here, on this one it does.
controller.autohidePref = false
controller.fullDisplays = [id &+ 1]
controller.compactTick(mouse: far, now: 117)
assert(timesShown == 2 && !hidden.ignoresMouseEvents)
controller.fullDisplays = [id]
controller.compactTick(mouse: far, now: 118)
assert(hidden.ignoresMouseEvents)

// The hidden main copy comes back at the edge of its own display, not from anywhere on a display below it.
controller.screen = s
assert(controller.atBottomEdge(NSPoint(x: s.frame.midX, y: s.frame.minY + 1)))
assert(!controller.atBottomEdge(NSPoint(x: s.frame.midX, y: s.frame.minY - 300)))
controller.screen = nil

// Right after a display change macOS moves windows itself. Only the window the user drags counts then.
let keeper = WindowKeeper()
func placed(_ y: CGFloat, height: CGFloat = 300, dragged: Int? = nil) -> [Int] {
    let b = CGRect(x: desk.minX, y: desk.minY + y, width: 400, height: height)
    keeper.tick([1, 2].map { SeenWindow(pid: 1, num: $0, bounds: b) }, displayID: id, screen: s, reserved: 0, dragged: dragged, fix: false)
    return [1, 2].filter { keeper.placed.contains($0) }
}
keeper.screensChanged()
assert(placed(0) == [] && placed(50) == [] && placed(100, dragged: 1) == [1] && placed(50) == [])
// Dragged to the edge and then tiled by macOS: the user chose the side, not to cover the dock.
keeper.settleUntil = 0
assert(placed(0, dragged: 1) == [1, 2] && placed(0, height: 700, dragged: 1) == [])

// Interrupted press and drag do not survive a display change.
controller.pressedID = "x"; controller.dragPoint = .zero; controller.hovering = true; controller.p = 1
controller.resetInteraction()
assert(controller.pressedID == nil && controller.dragPoint == nil && !controller.hovering && controller.p == 0)
controller.compactScreens = []
controller.compactRefresh()
assert(controller.compactPanels.isEmpty)
print("Panel placement, icons, clicks, menus, hiding and disconnection OK")
SWIFT
swiftc -swift-version 5 "$tmp/main.swift" -o "$tmp/check"
"$tmp/check"
