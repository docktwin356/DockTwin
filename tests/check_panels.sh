#!/bin/bash
# Render the preview panel off-screen, without launching or touching the user's Dock.
# Exit code 77 = skipped (no display). Set DOCKTWIN_SNAPSHOT=file.png to keep a picture of the bottom panel.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# No panel, app, file or Finder window opens on this Mac, nothing beeps and nothing is written to the user's log: it only counts here.
sed '/^app.delegate = controller/,$d; s/\(panel\.\)\{0,1\}orderFrontRegardless()/timesShown += 1/g; s/NSSound.beep()/beeps += 1/
s/\.popUp(positioning:/.countPopUp(positioning:/g
s/NSWorkspace\.shared\.open/Pretend.open/g; s/NSWorkspace\.shared\.activateFileViewerSelecting/Pretend.show/g
s/^func log(_ s: String) {/var logged: [String] = []; func log(_ s: String) { logged.append(s) }; func fileLog(_ s: String) {/' \
    Sources/DockTwin.swift > "$tmp/main.swift"
cat >> "$tmp/main.swift" <<'SWIFT'
var timesShown = 0, beeps = 0, directMenus = 0
extension NSMenu {
    @discardableResult func countPopUp(positioning item: NSMenuItem?, at point: NSPoint, in view: NSView?) -> Bool {
        directMenus += 1
        return false
    }
}
enum Pretend {
    typealias Done = (NSRunningApplication?, Error?) -> Void
    static var did: [String] = []
    @discardableResult static func open(_ u: URL) -> Bool { did.append("open " + u.lastPathComponent); return true }
    static func open(_ files: [URL], withApplicationAt u: URL, configuration: NSWorkspace.OpenConfiguration, completionHandler: Done?) {
        did.append("open \(files.count) with " + u.lastPathComponent)
    }
    static func openApplication(at u: URL, configuration: NSWorkspace.OpenConfiguration, completionHandler: Done? = nil) {
        did.append("launch " + u.lastPathComponent)
    }
    static func show(_ files: [URL]) { did += files.map { "show " + $0.lastPathComponent } }
}
mouseHeld = { false }                                      // whoever uses this Mac meanwhile may click
sinceKey = { .infinity }; sinceClick = { .infinity }       // and type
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
func titles(_ e: Entry) -> [String] { controller.buildMenu(for: e, on: id)?.items.map { $0.title } ?? [] }
assert(controller.buildMenu(for: Entry(sepSpec(1)), on: id) == nil)
assert(titles(trash).first == L("Open", "Öffnen"))
assert(titles(finder).contains(L("Show in Finder", "Im Finder zeigen")) && titles(finder).contains(L("Quit", "Beenden")))
assert(!titles(finder).contains(L("Remove from Dock", "Aus dem Dock entfernen")))

// Items that only appear with the Option key do not count for the place of the menu.
let quitMenu = controller.buildMenu(for: finder, on: id)!, trashMenu = controller.buildMenu(for: trash, on: id)!
assert(quitMenu.items.contains { $0.isAlternate } && visibleSize(quitMenu).height < quitMenu.size.height)
assert(visibleSize(trashMenu) == trashMenu.size)

// The menu says which display a window is on and brings it over. Nothing is moved here: the actions only count.
let desk = CGDisplayBounds(id), there: UInt32 = 900_000        // not the number of a real display
var windows: [AppWindow] = [], moved: [(String, CGRect)] = []
controller.windowsOf = { _ in windows }
controller.displays = { [(id, desk), (there, CGRect(x: desk.maxX, y: desk.minY, width: 1000, height: 800))] }
controller.place = { list, _, done in moved += list.map { ($0.0.title, $0.1) }; done() }
var events: [String] = []
controller.focus = { events.append($0.title) }
controller.reopen = { _ in events.append("open") }
func after(_ work: () -> Void) -> [String] {
    events = []; work()
    clickQueue.sync {}; RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
    return events
}
func window(_ title: String, _ x: CGFloat, main: Bool = false, mini: Bool = false, full: Bool = false, dialog: Bool = false) -> AppWindow {
    AppWindow(el: AXUIElementCreateSystemWide(), title: title, main: main, minimized: mini, fullScreen: full, modal: false,
              dialog: dialog, frame: CGRect(x: x, y: desk.minY + 250, width: 400, height: 300))
}
func outline(_ m: NSMenu) -> [String] {
    m.items.map { $0.isSeparatorItem ? "-" : ($0.isSectionHeader ? "# " : "") + $0.title + ($0.submenu.map { "\(outline($0))" } ?? "") }
}
func windowPart(_ on: UInt32) -> [String] {                  // everything above "Show in Finder"
    Array(outline(controller.buildMenu(for: finder, on: on)!).prefix { $0 != L("Show in Finder", "Im Finder zeigen") })
}
func choose(_ path: String...) {
    var menu = controller.buildMenu(for: finder, on: id)!
    for t in path.dropLast() { menu = menu.items.first { $0.title == t }!.submenu! }
    let item = menu.items.first { $0.title == path.last! }!
    _ = item.target!.perform(item.action!)
}
let x = desk.minX + 50, far1 = desk.maxX + 300, bringHere = L("Bring Here", "Hierher holen")
let thisOne = "# " + L("On This Display", "Auf diesem Bildschirm"), another = "# " + L("On Another Display", "Auf einem anderen Bildschirm")
windows = [window("A", x), window("", far1), window("B", x, mini: true)]
assert(windowPart(id) == ["A", "B", "-"])                                 // all here: as before, windows without a title do not count
windows = [window("C", far1), window("A", x)]
assert(windowPart(id) == [thisOne, "A", another, "C", "-", bringHere, "-"])
assert(windowPart(there) == [thisOne, "C", "# " + L("On “\(s.localizedName)”", "Auf „\(s.localizedName)“"), "A", "-", bringHere, "-"])
assert(after { choose(bringHere) } == ["open"])                            // and the app comes forward
var free = controller.freeArea(id)!
assert(moved.count == 1 && moved[0].0 == "C")
assert(moved[0].1 == carried(windows[0].frame, from: CGRect(x: desk.maxX, y: desk.minY, width: 1000, height: 800), to: free))
windows = [window("C", far1), window("D", far1, mini: true), window("E", far1, full: true), window("F", -90000)]
assert(windowPart(id) == [another, "C", "D", "E", "# " + L("Outside All Displays", "Außerhalb der Bildschirme"), "F", "-",
                          bringHere + "\(["C", "D", "F", "-", L("All Open Windows", "Alle offenen Fenster")])", "-"])
moved = []; choose(bringHere, "D"); choose(bringHere, "F")
assert(moved.map { $0.0 } == ["D", "F"] && moved.allSatisfy { free.contains($0.1) })      // even from outside all displays
moved = []; choose(bringHere, L("All Open Windows", "Alle offenen Fenster"))
assert(moved.map { $0.0 } == ["F", "C"])                                  // the front one comes last and stays in front, minimized ones stay in the Dock
windows = [window("C", far1), window("D", far1, mini: true)]
assert(windowPart(id) == [another, "C", "D", "-", bringHere + "\(["C", "D"])", "-"])
windows = [window("E", far1, full: true)]
assert(windowPart(id) == [another, "E", "-"])                             // full screen cannot be moved
// A press on the real Dock would raise every window, even if the right one already has focus.
func click(_ e: Entry, on display: UInt32) -> [String] { after { controller.focusHere(e, on: display) { events.append("press") } } }
let singleWindow = controller.activateOne
controller.activateOne = { _, w in events.append("only " + w.title); return true }
windows = [window("C", far1, main: true), window("A", x)]
assert(click(finder, on: id) == ["only A", "A"] && click(finder, on: there) == ["only C", "C"])
assert(click(trash, on: id) == ["press"])
// If the system cannot activate a specific window, retain the previous focus + Dock fallback.
controller.activateOne = { _, _ in false }
assert(click(finder, on: id) == ["A", "press"])
controller.activateOne = { _, w in events.append("only " + w.title); return true }
windows = [window("C", far1, main: true)]
assert(click(finder, on: id) == ["press"] && click(finder, on: there) == ["press"])
windows = [window("C", far1, main: true), window("A", x)]
UserDefaults.standard.register(defaults: ["windowsHere": false])
assert(click(finder, on: id) == ["press"])
UserDefaults.standard.register(defaults: ["windowsHere": true])
// An app that does not answer holds up its own click, not the dock. Clicks stay in order, and none of them moves a window.
let plain = Entry(Spec(id: "app:plain", kind: .app, url: nil, bundleID: "com.apple.finder", title: "", running: true, badge: nil))      // nothing to press or open
controller.windowsOf = { _ in usleep(400_000); return windows }
moved = []
let clicked = CACurrentMediaTime()
controller.activate(plain, on: id)
assert(CACurrentMediaTime() - clicked < 0.2)
controller.windowsOf = { _ in windows }
assert(click(finder, on: id) == ["only A", "A", "only A", "A"] && moved.isEmpty)
controller.activateOne = singleWindow
// Picked from the menu: first the window, then its app. An app that quit meanwhile is not started again.
final class Quit: NSRunningApplication, @unchecked Sendable { override var isTerminated: Bool { true } }
assert(after { controller.raise(windows[0], of: .current) } == ["C", "open"] && after { controller.raise(windows[0], of: Quit()) } == ["C"])
// Its app comes forward through the real Dock: opening it would often give another window the focus.
controller.press = { events.append($0 == nil ? "nothing to press" : "Dock"); return $0 != nil }
finder.ax = AXUIElementCreateSystemWide()
assert(after { choose("C") } == ["C", "Dock"] && after { choose(bringHere) } == ["Dock"] && moved.count == 1)
finder.ax = nil
assert(after { choose("C") } == ["C", "nothing to press", "open"])
controller.press = axPress; moved = []
assert(after { controller.bring([windows[0]], of: Quit(), dockItem: nil, to: id) }.isEmpty && moved.count == 1)
controller.displays = { [(id, desk)] }                                    // unplugged while the menu was open
assert(after { controller.bring([windows[1]], of: .current, dockItem: nil, to: there) }.isEmpty && moved.count == 1)
// An app started from a copy opens its window there, even if it puts the window back to its old place right afterwards.
// Not moved: questions and splash screens, several windows at once, and a window that is there already.
// On a made-up display: the free area of a real one changes when the real Dock wanders while these checks run.
let here: UInt32 = 900_001, beside = CGRect(x: desk.maxX, y: desk.minY, width: 1000, height: 800)
controller.displays = { [(here, desk), (there, beside)] }
var starts = 0
func starting(_ steps: [[AppWindow]], for seconds: Double = 0.1, firstAnswer: UInt32 = 0,
              _ clicks: (Entry, (NSRunningApplication) -> Void) -> Void = { e, _ in controller.activate(e, on: here) }) -> [CGRect] {
    starts += 1
    controller.clickedOn = [:]                                            // ends what the starts before are still waiting for
    let e = Entry(Spec(id: "app:\(starts)", kind: .app, url: nil, bundleID: nil, title: "", running: false, badge: nil))      // nothing to press or open
    let lock = NSLock()
    var rest = steps, app: NSRunningApplication?, wait = firstAnswer
    func launch(_ started: NSRunningApplication) { lock.withLock { app = started } }
    controller.find = { _, _ in lock.withLock { app } }
    controller.windowsOf = { app in
        if app.isTerminated { return [] }
        return lock.withLock { usleep(wait); wait = 0; return rest.count > 1 ? rest.removeFirst() : rest[0] }
    }
    moved = []
    clicks(e, launch)
    launch(.current)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    return moved.map { $0.1 }
}
let ask = window("Question", far1, dialog: true), away = window("W", far1), arrived = window("W", x)
let expected = carried(away.frame, from: beside, to: desk)
assert(starting([[], [ask], [ask, away], [arrived]], for: 0.6) == [expected])
assert(starting([[away], [arrived], [away], [arrived]], for: 0.6) == [expected, expected])
mouseHeld = { true }
assert(starting([[away]], for: 0.6).isEmpty)               // a button is held down, the window may be on its way elsewhere
mouseHeld = { false }
assert(starting([[away, window("X", far1)], [away]], for: 0.6).isEmpty && starting([[arrived]]).isEmpty && starting([[]]).isEmpty)
assert(starting([[away], [window("X", far1)]], for: 0.6).count > 1)        // the first one closes, its successor comes along
for other in [ask, window("W", far1, mini: true), window("W", far1, full: true)] { assert(starting([[other]]).isEmpty) }
// The same goes for the looks afterwards: minimized meanwhile, or not the only window any more.
for later in [[window("W", far1, mini: true)], [away, window("X", far1)]] { assert(starting([[away], later], for: 0.6) == [expected]) }
// A slow answer may lack a window, and an app may quit and start itself again before it shows one.
assert(starting([[away], [away, window("X", far1)]], for: 0.6, firstAnswer: 300_000).isEmpty)
assert(starting([[away]], for: 0.6) { e, launch in controller.activate(e, on: here); launch(Quit()); usleep(100_000) }.first == expected)
UserDefaults.standard.register(defaults: ["windowsHere": false])
assert(starting([[away]]).isEmpty)
UserDefaults.standard.register(defaults: ["windowsHere": true])
// The last click decides where, also a click on another copy while the app is still starting. Running apps stay put.
let last = starting([[away]], for: 0.6) { e, _ in controller.activate(e, on: there); controller.activate(e, on: here) }
assert(!last.isEmpty && last.allSatisfy { $0 == expected })
assert(starting([[away]]) { e, _ in controller.activate(e, on: here); controller.activate(e, on: there) }.isEmpty)
assert(starting([[away]]) { e, launch in controller.activate(e, on: here); launch(.current); controller.activate(e, on: there) }.isEmpty)
assert(starting([[away]]) { e, launch in launch(.current); controller.activate(e, on: here) }.isEmpty)
controller.find = findApp
controller.displays = { [(id, desk), (there, beside)] }
// Free area: without menu bar, real Dock and the main copy, counted from the top left.
let visible = s.visibleFrame, height = CGDisplayBounds(CGMainDisplayID()).height
free = controller.freeArea(id)!
assert(free == CGRect(x: visible.minX, y: height - visible.maxY, width: visible.width, height: visible.height))
controller.screen = s; controller.displayID = id; controller.restSlabH = 200
assert(controller.freeArea(id)!.maxY == min(free.maxY, desk.maxY - 200 - bottomGap - windowMargin) && controller.freeArea(id)!.minY == free.minY)
controller.autohidePref = true
assert(controller.freeArea(id)! == free)                                  // the copy hides itself: nothing to keep clear of
controller.autohidePref = false; controller.screen = nil; controller.displayID = 0; controller.restSlabH = 62
controller.windowsOf = appWindows; controller.displays = activeDisplays; controller.focus = { $0.raise() }; controller.reopen = openApp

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
let finderPid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.processIdentifier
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

// Resting on a running app asks DockDoor for a preview of its windows, like on the real Dock. Here the requests only count.
var asked: [NSAppleEventDescriptor] = []
controller.sendPreview = { asked.append($0) }
controller.dockDoor = { DockDoor(pid: 4711, delay: 0.2) }
func text(_ e: NSAppleEventDescriptor, _ key: String) -> String { e.paramDescriptor(forKeyword: fourCC(key))?.stringValue ?? "" }
func numbers(_ e: NSAppleEventDescriptor, _ key: String) -> [CGFloat] { text(e, key).split(separator: ",").map { CGFloat(Double($0)!) } }
func same(_ a: [CGFloat], _ b: [CGFloat]) -> Bool { a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 0.2 } }
func names() -> String { asked.map { $0.eventID == fourCC("shpr") ? "show" : $0.eventID == fourCC("hdpr") ? "hide" : "?" }.joined(separator: " ") }
func rest(_ at: NSPoint, _ from: Double, _ to: Double, pressed: Bool = false) {
    for t in stride(from: from, through: to, by: 0.1) { controller.previewTick(mouse: at, pressed: pressed, now: t) }
}
func bottomDock(_ side: Int) {
    UserDefaults.standard.register(defaults: ["edge." + key: side, "dockDoorPreviews": true])
    controller.compactPanels.removeAll()
    controller.compactRefresh()
    controller.fullDisplays = []                           // whatever is in full screen on this Mac right now
    controller.compactTick(mouse: far, now: 200)
}
func over(_ i: Int) -> NSRect { let w = controller.compactPanels[id]!.frame; return buttons()[i].frame.offsetBy(dx: w.minX, dy: w.minY) }
func mid(_ r: NSRect) -> NSPoint { NSPoint(x: r.midX, y: r.midY) }
let top = CGDisplayBounds(CGMainDisplayID()).height
// While macOS asks for permission, requests wait in line. Afterwards the old ones are dropped instead of all shown at once.
var sent = ""
previewQueue.suspend(); previewSoon { sent += "old " }; usleep(1_050_000); previewQueue.resume()
previewSoon { sent += "new " }
previewQueue.sync {}
assert(sent == "new ", sent)
if let pid = finderPid {
    bottomDock(0)
    let app = mid(over(0)), bin = mid(over(1)), nearby = NSPoint(x: app.x + 1, y: app.y)
    rest(app, 199, 199.5)
    assert(asked.isEmpty)                                                           // clicked above and not left since
    rest(far, 199.6, 199.7); rest(app, 200, 201)
    assert(names() == "show")                                                       // once
    let e = asked[0], r = over(0)
    assert(e.eventClass == fourCC("DKDR") && e.paramDescriptor(forKeyword: keyDirectObject)?.stringValue == "\(pid)")
    assert(text(e, "bytp") == "pid" && text(e, "dkpo") == "bottom")
    assert(same(numbers(e, "dkfr"), [r.minX, r.minY, r.width, r.height]))            // from the bottom left
    assert(same(numbers(e, "atps"), [r.midX, top - r.midY]))                         // from the top left
    rest(bin, 202, 203)                                                             // the Trash has no windows
    rest(far, 204, 204.1); rest(app, 205, 205.1); rest(bin, 205.2, 205.2)            // just passing
    assert(names() == "show")
    rest(far, 206, 206.1); rest(app, 207, 208)
    assert(names() == "show show")
    // A click or a menu takes the preview away. It stays away until the pointer leaves the icon.
    press([event(.leftMouseUp, on)])
    rest(app, 208.1, 210)
    assert(names() == "show show hide")
    rest(far, 211, 211.1); buttons()[0].rightMouseDown(with: event(.rightMouseDown, on)); rest(app, 212, 213)
    assert(names() == "show show hide")                                             // clicked before the first look
    // Icons can slide under a still pointer, for example when the app opens. Nothing until the pointer itself moves.
    rest(far, 213.1, 213.2); controller.dismissPreview("another icon", at: app); rest(app, 213.3, 213.9)
    assert(names() == "show show hide")
    rest(nearby, 214, 214.5)
    assert(names() == "show show hide show")
    // Nothing over an open menu. Afterwards the clicked icon stays quiet, wherever the pointer has been meanwhile.
    let win = controller.compactPanels[id]!, clicked = "\(id)-\(buttons()[0].entry!.id)"
    controller.dismissPreview(clicked, at: far); asked = []
    win.busy = true; rest(bin, 215, 215.1); rest(nearby, 215.2, 215.9); win.busy = false; rest(app, 216, 216.9)
    assert(asked.isEmpty)
    rest(far, 217, 217.1); win.busy = true; rest(app, 217.2, 217.9); win.busy = false
    assert(asked.isEmpty)
    // Dragging a file over an icon and dropping it there shows nothing either.
    rest(far, 218, 218.1); rest(app, 218.2, 219, pressed: true); rest(app, 219.1, 220); rest(nearby, 220.1, 221)
    rest(far, 221.1, 221.2); rest(app, 221.3, 221.4, pressed: true); controller.rest.skip("another icon"); rest(app, 221.5, 221.9)
    assert(asked.isEmpty)
    // Not while hidden, not at the side (DockDoor would cover the icons above), not without DockDoor, not when switched off.
    rest(far, 222, 222.1); win.ignoresMouseEvents = true; rest(app, 222.2, 223); win.ignoresMouseEvents = false
    var looked = 0
    controller.dockDoor = { looked += 1; return nil }; rest(far, 224, 224.1); rest(app, 224.2, 226)
    assert(looked == 1)                                                             // not ten times a second
    controller.dockDoor = { DockDoor(pid: 4711, delay: 0.2) }
    bottomDock(1); rest(far, 227, 227.1); rest(mid(over(0)), 227.2, 228)
    bottomDock(0); UserDefaults.standard.register(defaults: ["dockDoorPreviews": false]); rest(far, 229, 229.1); rest(app, 229.2, 230)
    assert(asked.isEmpty)
    UserDefaults.standard.register(defaults: ["dockDoorPreviews": true])

    // The main copy: the preview sits above the icon in its current, magnified size.
    asked = []
    controller.compactPanels[id]!.ignoresMouseEvents = true
    controller.screen = s; controller.displayID = id; controller.largeSize = 96; controller.magnifyOn = true
    controller.entries.forEach { $0.presence = 1 }
    controller.layoutAndDraw(expanded: false, now: 300)
    let spot = NSPoint(x: finder.slotX + finder.slotW / 2, y: finder.iconRect.midY)
    controller.hovering = true; controller.hoverX = spot.x; controller.p = 1
    controller.layoutAndDraw(expanded: true, now: 300)
    assert(finder.iconRect.height > 90)
    rest(spot, 300, 301)
    assert(names() == "show")
    assert(same(numbers(asked[0], "dkfr"), [finder.slotX, controller.slabRect.minY, finder.slotW, finder.iconRect.maxY - controller.slabRect.minY]))
    rest(NSPoint(x: spot.x, y: s.frame.minY - 200), 302, 303)                         // same place, but on a display below
    assert(names() == "show")
    rest(spot, 304, 305)
    assert(names() == "show show")
    let local = NSPoint(x: spot.x - controller.panel.frame.minX, y: spot.y - controller.panel.frame.minY)
    controller.mouseDown(NSEvent.mouseEvent(with: .leftMouseDown, location: local, modifierFlags: [], timestamp: 0,
                                            windowNumber: controller.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
    controller.resetInteraction()
    controller.hovering = true; rest(spot, 306, 307)
    assert(names() == "show show hide")
    rest(far, 308, 308.1); controller.hovering = false; rest(spot, 308.2, 309)         // the dock is not active: nothing
    assert(names() == "show show hide")
    controller.hovering = true; controller.menuOpen = true; rest(spot, 310, 311)       // nor over its menu
    controller.menuOpen = false; rest(far, 311.1, 311.2)
    assert(names() == "show show hide")
    rest(spot, 312, 313)
    assert(names() == "show show hide show")
    controller.screen = nil; controller.displayID = 0
}

// Magnification like the real Dock, here on a display 1.5 times as wide: a full bar, the pointer moves along it.
do {
    let sf = s.frame, before = controller.entries
    let bar = (0..<Int(sf.width / 45)).map { Entry(Spec(id: "app:\($0)", kind: .app, url: finder.url, bundleID: nil, title: "App \($0)", running: false)) }
        + [Entry(sepSpec(1)), Entry(trashSpec)]
    controller.entries = bar
    controller.screen = s; controller.displayID = id; controller.magnifyOn = true; controller.hovering = false; controller.p = 0
    controller.baseTile = 64; controller.realTile = 64; controller.largeSize = 80; controller.realLength = sf.width / 1.5
    func draw(_ x: CGFloat, _ p: CGFloat) { controller.hoverX = x; controller.p = p; controller.layoutAndDraw(expanded: p > 0, now: 400) }
    func near(_ a: CGFloat, _ b: CGFloat, _ by: CGFloat = 0.01) -> Bool { abs(a - b) <= by }
    draw(0, 0)
    let calm = controller.slabRect, e = bar[bar.count / 2], sep = bar[bar.count - 2]
    let rest = e.iconRect.width, middle = e.slotX + e.slotW / 2, sepRest = sep.slotW
    let real = rest * (sf.width / 1.5 * 0.96 - 13) / (sf.width * 0.96 - 13)      // both bars are as long as their display allows
    let peak = rest * 80 / real
    assert(calm.minX > sf.minX && calm.maxX < sf.maxX && peak > 80 && controller.panel.frame == calm)
    // Exactly the real Dock's factor in the middle of an icon, and enough pixels for it.
    draw(middle, 1)
    assert(near(e.iconRect.width, peak) && near(e.iconRect.midX, middle) && near(controller.maxSizeNow, peak))
    assert(CGFloat(e.bigImage!.width) >= floor(peak * s.backingScaleFactor))
    // The bar runs past both edges of the display. Its window does not, and the pointer over there is not over the bar.
    assert(controller.slabRect.minX < sf.minX && controller.slabRect.maxX > sf.maxX)
    assert(controller.panel.frame.minX == sf.minX && controller.panel.frame.maxX == sf.maxX)
    controller.hovering = true
    assert(controller.inZone(NSPoint(x: sf.minX, y: calm.midY)) && controller.inZone(NSPoint(x: sf.maxX - 1, y: calm.midY)))
    assert(!controller.inZone(NSPoint(x: sf.minX - 1, y: calm.midY)) && !controller.inZone(NSPoint(x: sf.maxX, y: calm.midY)))
    // Gentle at both ends of the movement: a quarter of the time gives a seventh of the growth.
    draw(middle, 0.25); assert(near((e.iconRect.width - rest) / (peak - rest), 0.146, 0.002))
    draw(middle, 0.5); assert(near((e.iconRect.width - rest) / (peak - rest), 0.5, 0.002))
    // The pointer always stays on the icon it was on, and at either end the bar ends where it does at rest.
    for x in stride(from: calm.minX + 1, to: calm.maxX, by: 7) {
        let at = NSPoint(x: x, y: calm.midY)
        draw(x, 0); let a = controller.entry(at: at)
        draw(x, 1); assert(controller.entry(at: at) === a)
    }
    draw(calm.minX + 1, 1); assert(near(controller.slabRect.minX, calm.minX, 1) && controller.slabRect.maxX > calm.maxX + 9)
    bar[0].slotW += bar[0].slotX - sf.minX + 30; bar[0].slotX = sf.minX - 30          // DockDoor hears only about the part on this display
    assert(controller.hoveredIcon(NSPoint(x: calm.minX + 1, y: calm.midY))!.frame.minX == sf.minX)
    draw(calm.maxX - 1, 1); assert(near(controller.slabRect.maxX, calm.maxX, 1) && controller.slabRect.minX < calm.minX - 9)
    assert(sep.slotW > sepRest * 1.2)                                                // separators grow along, as measured
    // There is room for the name label even while the magnified icon bounces.
    controller.dragPoint = NSPoint(x: middle, y: calm.midY); e.bounceStart = 400 - bouncePeriod / 2; draw(middle, 1)
    assert(near(e.iconRect.minY, controller.iconBaseY + rest * 0.6) && !controller.labelBG.isHidden)
    assert(controller.labelBG.frame.maxY <= controller.panel.frame.height)
    controller.dragPoint = nil; e.bounceStart = nil
    // Dragging within the magnified icon does not take it out of the Dock, not even once it has shrunk again.
    draw(middle, 1); let top = e.iconRect.maxY
    for p in [1, 0] as [CGFloat] {
        draw(middle, p)
        assert(!controller.pullRemoves(NSPoint(x: middle, y: top + 3)) && controller.pullRemoves(NSPoint(x: middle, y: top + rest)))
    }
    // It takes 0.13 s, in both directions.
    controller.p = 0; controller.grow(0.065); assert(near(controller.p, 0.5))
    controller.grow(0.07); assert(controller.p == 1)
    controller.hovering = false; controller.grow(0.065); assert(near(controller.p, 0.5))
    controller.grow(0.07); assert(controller.p == 0)
    // Switched off in the Dock settings: nothing grows.
    controller.hovering = true; controller.magnifyOn = false; controller.grow(1); assert(controller.p == 0)
    draw(middle, 1); assert(near(e.iconRect.width, rest) && controller.slabRect == calm)
    assert(controller.pullRemoves(NSPoint(x: middle, y: calm.maxY + rest * 0.8 + 1)))
    // More icons than fit even at the smallest size: the window still ends at the edges of the display.
    controller.entries = (0..<Int(sf.width / 12)).map { _ in Entry(sepSpec(1)) } + (0..<Int(sf.width / 16)).map { _ in Entry(trashSpec) }
    draw(middle, 0)
    assert(controller.slabRect.width > sf.width && controller.panel.frame.minX == sf.minX && controller.panel.frame.maxX == sf.maxX)
    controller.hovering = false; controller.p = 0; controller.magnifyOn = true
    controller.entries = before; controller.screen = nil; controller.displayID = 0
}

// Long window lists and Bring Here stay above bottom docks, including a magnified icon on the main copy.
do {
    let normal = controller.popUp
    controller.windowsOf = { _ in (0..<200).map { window("Window \($0)", far1) } }
    controller.displays = { [(id, desk), (there, beside)] }
    var calls = 0
    func expect(_ icon: NSRect, _ side: Int, main: Bool = false) {
        controller.popUp = { menu, at in
            calls += 1
            assert(controller.menuOpen == main)
            assert(at == menuCorner(side: side, icon: icon, menu: visibleSize(menu)))
            let sub = menu.items.first { $0.title == bringHere }!.submenu!
            for m in [menu, sub] {
                assert(m.numberOfItems >= 200 && m.delegate === m)
                let area = m.delegate!.confinementRect!(for: m, on: s)
                assert(side == 0 ? area.minY == icon.maxY + 4 && area.maxY == s.visibleFrame.maxY : area == .zero)
            }
        }
    }
    for side in 0...2 {
        bottomDock(side)
        expect(over(0), side)
        buttons()[0].onMenu()
    }
    controller.screen = s; controller.displayID = id
    controller.layoutAndDraw(expanded: false, now: 500)
    let rest = finder.iconRect
    controller.hoverX = rest.midX; controller.p = 1
    controller.layoutAndDraw(expanded: true, now: 500)
    assert(finder.iconRect.height > rest.height)
    expect(finder.iconRect, 0, main: true)
    finder.iconRect = rest                  // showMenu must use the freshly drawn frame
    controller.showMenu(finder)
    assert(calls == 4 && !controller.menuOpen && directMenus == 0)
    controller.screen = nil; controller.displayID = 0; controller.hovering = false; controller.p = 0
    controller.windowsOf = appWindows; controller.displays = activeDisplays; controller.popUp = normal
}

// A click on a folder shows what is in it, next to the icon. Nothing is opened here: the actions only count.
do {
    // The real Finder may have windows on several displays. Never activate them in this test.
    controller.windowsOf = { _ in [] }
    defer { controller.windowsOf = appWindows }
    let before = controller.entries, fm = FileManager.default
    let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("Folder")
    for d in ["Sub", "Tool.app"] { try! fm.createDirectory(at: root.appendingPathComponent(d), withIntermediateDirectories: true) }
    for f in ["b 10", "b 2", "Sub/inner"] { assert(fm.createFile(atPath: root.appendingPathComponent(f).path, contents: nil)) }
    let e = Entry(Spec(id: "dir:x", kind: .folder, url: root, bundleID: nil, title: "Folder", running: false, badge: nil))
    controller.entries = [finder, e, trash]
    _ = controller.renderIcon(e)
    var shown: [FolderMenu] = [], places: [NSPoint] = [], isBusy: () -> Bool = { false }
    controller.popUp = { menu, at in assert(isBusy()); shown.append(menu as! FolderMenu); places.append(at) }
    func wait(_ seconds: Double = 5, for done: () -> Bool) {              // a busy machine may need more than 0.1 s for the first look
        let end = Date(timeIntervalSinceNow: seconds)
        while !done() && Date() < end { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
    }
    func pick(_ m: NSMenu, _ title: String, _ mods: NSEvent.ModifierFlags = []) {
        app.postEvent(event(.leftMouseUp, .zero, mods), atStart: true)
        _ = app.nextEvent(matching: .leftMouseUp, until: nil, inMode: .default, dequeue: true)      // now the current event
        let row = m.items.first { $0.title == title }!
        _ = row.target!.perform(row.action!, with: row)
    }
    let last = L("Open in Finder", "Im Finder öffnen"), tool = fm.displayName(atPath: root.appendingPathComponent("Tool.app").path)
    for side in [0, 1, 2] {
        bottomDock(side)
        let win = controller.compactPanels[id]!, icon = over(1)
        isBusy = { win.busy }
        buttons()[1].onOpen([])
        wait { !shown.isEmpty }
        let m = shown.removeFirst()
        assert(outline(m) == ["b 2", "b 10", "Sub[]", tool, "-", last], "\(outline(m))")
        assert(places.removeFirst() == menuCorner(side: side, icon: icon, menu: m.size) && !win.busy)
        // Long lists stay above a dock at the bottom edge.
        let area = m.confinementRect(for: m, on: s)
        assert(side == 0 ? area.minY == icon.maxY + 4 && area.maxY == s.visibleFrame.maxY : area == .zero)
    }
    // The rows: a click opens, with ⌘ the Finder shows it. Subfolders are read when they unfold, and can be clicked themselves.
    controller.activate(e, on: id); wait { !shown.isEmpty }
    var m = shown.removeFirst(), inner = m.items[2].submenu as! FolderMenu
    Pretend.did = []; pick(m, "b 2"); pick(m, "b 2", .command); pick(m, last); pick(m, "Sub")
    assert(Pretend.did == ["open b 2", "show b 2", "open Folder", "open Sub"], "\(Pretend.did)")
    if m.items[0].responds(to: Selector(("preferredImageVisibility"))) { assert(m.items[0].value(forKey: "preferredImageVisibility") as? Int == 1) }
    assert(m.items[0].image!.size == NSSize(width: 16, height: 16) && inner.numberOfItems == 0)
    inner.delegate!.menuNeedsUpdate!(inner); wait { inner.numberOfItems == 3 }
    assert(outline(inner) == ["inner", "-", last])
    inner.menuNeedsUpdate(inner)
    assert(inner.numberOfItems == 3)                                                // once is enough
    Pretend.did = []; pick(inner, "inner"); assert(Pretend.did == ["open inner"])
    // An app counts as clicked in the Dock, on this display.
    Pretend.did = []; finder.flashUntil = 0; controller.clickedOn = [:]
    controller.openItem(finder.url!, inFinder: false, on: id)
    assert(controller.clickedOn == [finder.id: id] && finder.flashUntil > 0)        // its icon answers
    wait { Pretend.did.count == 1 }
    controller.openItem(root.appendingPathComponent("Tool.app"), inFinder: false, on: id); wait { Pretend.did.count == 2 }
    assert(Pretend.did == ["launch Finder.app", "launch Tool.app"] && controller.clickedOn.count == 2)
    // Another version of an app in the Dock has the same identifier. The one that was clicked opens.
    let twin = root.deletingLastPathComponent().appendingPathComponent("Twin.app")
    try! fm.createDirectory(at: twin.appendingPathComponent("Contents"), withIntermediateDirectories: true)
    assert((["CFBundleIdentifier": finder.bundleID!] as NSDictionary).write(to: twin.appendingPathComponent("Contents/Info.plist"), atomically: true))
    Pretend.did = []; finder.flashUntil = 0
    controller.openItem(twin, inFinder: false, on: id); wait { Pretend.did.count == 1 }
    assert(Pretend.did == ["launch Twin.app"] && finder.flashUntil == 0 && controller.clickedOn["app:" + twin.path] == id)
    // Sorted by date only the newest count, otherwise five hundred.
    func list(_ n: Int, _ order: Int) -> FolderMenu {
        let f = FolderMenu(root, order: order, above: nil, read: { _, _ in [] }, choose: { _, _ in })
        f.fill((0..<n).map { FolderItem(url: root.appendingPathComponent("\($0)"), name: "\($0)", folder: false) })
        return f
    }
    func more(_ n: Int) -> String { L("\(n) More in Finder", "\(n) weitere im Finder") }
    for order in [2, 3, 4] { assert(list(30, order).items.map { $0.title }.suffix(3) == ["24", "", more(5)]) }
    assert(list(25, 2).items.last!.title == last && list(500, 1).items.last!.title == last && list(501, 5).items.last!.title == more(1))
    assert(outline(list(0, 1)) == [last])
    let long = String(repeating: "x", count: 60) + ".pdf"
    m = FolderMenu(root, order: 1, above: nil, read: { _, _ in [] }, choose: { _, _ in })
    m.fill([FolderItem(url: root, name: long, folder: false)])
    assert(m.items[0].title.count == 50 && m.items[0].title.hasSuffix("xx.pdf") && m.items[0].toolTip == long)
    // Not readable or not allowed: the Finder opens it, as before.
    Pretend.did = []; controller.readFolder = { _, _ in nil }
    controller.activate(e, on: id); wait { !Pretend.did.isEmpty }
    assert(Pretend.did == ["open Folder"] && shown.isEmpty)
    // macOS asks for permission first, or a network drive takes its time: the click does not hold up the dock, the list follows.
    // Not if something else was clicked or typed meanwhile.
    controller.readFolder = { _, _ in usleep(250_000); return [] }
    func slow(_ meanwhile: () -> Void = {}) -> Int {
        shown = []; Pretend.did = []
        let start = CACurrentMediaTime()
        controller.activate(e, on: id)
        assert(CACurrentMediaTime() - start < 0.2 && shown.isEmpty)
        meanwhile(); wait(0.5) { !shown.isEmpty || !Pretend.did.isEmpty }
        return shown.count
    }
    assert(slow() == 1 && Pretend.did.isEmpty)
    assert(slow { controller.dismissPreview(nil) } == 0 && Pretend.did.isEmpty)
    sinceKey = { 0 }; assert(slow() == 0 && Pretend.did.isEmpty); sinceKey = { .infinity }
    assert(slow { controller.dismissPreview(nil); controller.activate(e, on: id) } == 1)      // clicked twice: one list
    wait(0.2) { shown.count > 1 }; assert(shown.count == 1 && Pretend.did.isEmpty)
    assert(slow { RunLoop.main.run(mode: .eventTracking, before: Date(timeIntervalSinceNow: 0.4)) } == 0)      // another menu is open
    let hidden = controller.compactPanels[id]!
    hidden.ignoresMouseEvents = true; assert(slow() == 0 && Pretend.did == ["open Folder"]); hidden.ignoresMouseEvents = false
    inner = FolderMenu(root, order: 1, above: nil, read: controller.readFolder, choose: { _, _ in })
    inner.menuNeedsUpdate(inner)
    assert(outline(inner) == [L("Loading…", "Wird geladen …")] && !inner.items[0].isEnabled)
    wait { inner.items[0].title == last }
    assert(outline(inner) == [last])
    // On a slow drive the subfolders of a list that came late are slow, too. They still arrive while it is open.
    controller.readFolder = { d, _ in usleep(150_000); return d == root ? [FolderItem(url: root.appendingPathComponent("Sub"), name: "Sub", folder: true)] : [] }
    let normal = controller.popUp
    controller.popUp = { menu, at in
        let sub = menu.items[0].submenu as! FolderMenu
        sub.menuNeedsUpdate(sub); wait(1) { sub.items[0].title == last }
        assert(outline(sub) == [last], "\(outline(sub))"); normal(menu, at)
    }
    assert(slow() == 1); controller.popUp = normal
    // The main copy does the same and stays in place meanwhile.
    controller.readFolder = folderItems; controller.compactPanels[id]!.orderOut(nil); controller.compactPanels.removeAll()
    controller.screen = s; controller.displayID = id; controller.entries.forEach { $0.presence = 1 }
    controller.layoutAndDraw(expanded: false, now: 500)
    isBusy = { controller.menuOpen }; shown = []; places = []; Pretend.did = []
    controller.activate(e, on: id); wait { !shown.isEmpty }
    assert(places == [menuCorner(side: 0, icon: e.iconRect, menu: shown[0].size)] && !controller.menuOpen)
    controller.revealTarget = 0; controller.activate(e, on: id); wait { !Pretend.did.isEmpty }; controller.revealTarget = 1
    assert(Pretend.did == ["open Folder"] && shown.count == 1)
    controller.screen = nil; controller.displayID = 0; controller.entries = before
}

// News about versions: only asked for when switched on, once a day, and an hour later if there was no answer.
assert(newer("v1.10.0", than: "1.9.2") == "1.10.0" && newer("v1.4.1", than: "1.4.0") == "1.4.1")
for tag in ["v1.4.0", "v1.3.9", "v2.0.0-beta", "latest", ""] { assert(newer(tag, than: "1.4.0") == nil) }
var looks = 0, answer: String? = "v99.0.0"
controller.latest = { looks += 1; $0(answer) }
controller.setTellsNews(false)                                            // also clears what an aborted run left behind
controller.lookForNews()
assert(looks == 0 && controller.news == nil)
controller.setTellsNews(true)
controller.nextLook = 0; controller.lookForNews()
assert(looks == 1 && controller.news == "99.0.0")
UserDefaults.standard.set(Date().timeIntervalSince1970 - 90_000, forKey: "latestLook"); answer = nil
controller.lookForNews(); controller.lookForNews()
assert(looks == 2 && controller.news == "99.0.0")                         // offline: what is known stays
controller.nextLook = 0; answer = "v" + appVersion; controller.lookForNews()
assert(looks == 3 && controller.news == nil)                              // updated meanwhile
controller.latest = { controller.setTellsNews(false); $0("v99.0.0") }     // switched off while waiting for the answer
controller.setTellsNews(true)
assert(controller.news == nil && ["tellNewVersion", "latestVersion", "latestLook"].allSatisfy { UserDefaults.standard.object(forKey: $0) == nil })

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
