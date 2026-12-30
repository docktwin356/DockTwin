"""Where windows are and where they go when you bring them to another display."""
import unittest

from test_dock import extract, line, run_swift


class WindowTests(unittest.TestCase):
    def test_display_holding(self):
        run_swift(extract("func displayHolding("), """
import Foundation
let mac = CGRect(x: 0, y: 0, width: 1280, height: 832), left = CGRect(x: -1920, y: -200, width: 1920, height: 1080)
let all: [(id: UInt32, bounds: CGRect)] = [(1, mac), (2, left)]
func on(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> UInt32? { displayHolding(CGRect(x: x, y: y, width: w, height: h), in: all) }
assert(on(100, 100, 400, 300) == 1 && on(-1000, -100, 400, 300) == 2)
assert(on(-100, 100, 400, 300) == 1 && on(-300, 100, 400, 300) == 2)      // across the edge: the larger part counts
assert(on(1000, 700, 900, 900) == 1)                                      // mostly off all displays
assert(on(5000, 5000, 400, 300) == nil)
assert(on(-1000, 0, 0, 0) == nil)                                         // no size, no place
""")

    def test_window_to_focus(self):
        run_swift("import ApplicationServices", extract("struct AppWindow {"), extract("func displayHolding("),
                  extract("func windowToFocus("), """
let all: [(id: UInt32, bounds: CGRect)] = [(1, CGRect(x: 0, y: 0, width: 1000, height: 800)), (2, CGRect(x: 1000, y: 0, width: 1000, height: 800))]
func window(_ title: String, _ on: Int, main: Bool = false, mini: Bool = false, modal: Bool = false) -> AppWindow {
    AppWindow(el: AXUIElementCreateSystemWide(), title: title, main: main, minimized: mini, fullScreen: false, modal: modal,
              frame: CGRect(x: on * 1000 - 900, y: 100, width: 400, height: 300))
}
func pick(_ windows: AppWindow...) -> String? { windowToFocus(windows, on: 1, displays: all)?.title }
// Windows on several displays: only one window here comes forward. Without it an ordinary click would raise all of them.
assert(pick(window("B", 2, main: true), window("A1", 1), window("A2", 1)) == "A1")
assert(pick(window("B", 2, main: true), window("", 1)) == "")                    // no title needed
assert(pick(window("B", 2), window("A", 1)) == "A")                              // no main window at all
// Last used here: the main window stays the one, even behind others and although it is already the main one.
assert(pick(window("A1", 1), window("B", 2), window("A2", 1, main: true)) == "A2")
assert(pick(window("A", 1, main: true), window("B", 2)) == "A")
// All open windows are here: an ordinary click, macOS does it right.
assert(pick(window("A", 1)) == nil && pick(window("A1", 1), window("A2", 1, main: true)) == nil)
// Nothing open here: an ordinary click.
assert(pick() == nil && pick(window("B", 2, main: true)) == nil)
// Minimized windows stay in the Dock and do not count, neither here nor elsewhere.
assert(pick(window("B", 2, main: true), window("A", 1, mini: true)) == nil)
assert(pick(window("B", 2, main: true), window("A1", 1, mini: true), window("A2", 1)) == "A2")
assert(pick(window("A", 1, main: true), window("B", 2, mini: true)) == nil)
assert(pick(window("A1", 1), window("A2", 1, main: true), window("B", 2, mini: true)) == nil)
assert(pick(window("A1", 1, main: true, mini: true), window("A2", 1), window("B", 2)) == "A2")
// A dialog waits for an answer: macOS brings it forward, wherever it is.
assert(pick(window("Save?", 2, main: true, modal: true), window("A", 1)) == nil)
assert(pick(window("Save?", 1, main: true, modal: true), window("B", 2)) == nil)
assert(pick(window("A", 1, main: true), window("Save?", 2, modal: true)) == nil)

// The display holding the largest part counts, also left of, above (negative coordinates) and below the main display.
let around: [(id: UInt32, bounds: CGRect)] = [(1, CGRect(x: 0, y: 0, width: 1000, height: 800)),
    (2, CGRect(x: -1600, y: -100, width: 1600, height: 900)), (3, CGRect(x: 0, y: -900, width: 1000, height: 900)),
    (4, CGRect(x: 0, y: 800, width: 1000, height: 800))]
func at(_ title: String, _ x: CGFloat, _ y: CGFloat, main: Bool = false) -> AppWindow {
    AppWindow(el: AXUIElementCreateSystemWide(), title: title, main: main, minimized: false, fullScreen: false, modal: false,
              frame: CGRect(x: x, y: y, width: 400, height: 300))
}
func pick(on id: UInt32, _ windows: AppWindow...) -> String? { windowToFocus(windows, on: id, displays: around)?.title }
let here = at("here", 100, 100, main: true), left = at("left", -1000, 100), above = at("above", 100, -600), below = at("below", 100, 1000)
for (id, name) in [(UInt32(1), "here"), (2, "left"), (3, "above"), (4, "below")] { assert(pick(on: id, here, left, above, below) == name) }
assert(pick(on: 2, at("mostly here", -100, 100, main: true), left) == "left")     // 3/4 of the main window are on display 1
assert(pick(on: 2, at("mostly left", -300, 100, main: true), here) == "mostly left")
assert(pick(on: 3, at("mostly here", 100, -100, main: true), above) == "above")  // 2/3 of the main window are on display 1
assert(pick(on: 3, at("mostly above", 100, -200, main: true), here) == "mostly above")
assert(pick(on: 1, at("A1", -100, 100), at("A2", 500, 100)) == nil)              // sticking out is not a second display
""")

    def test_click_in_the_real_dock(self):
        run_swift("import ApplicationServices\nimport QuartzCore\nfunc log(_ s: String) {}\nfunc dockClickAction(at p: CGPoint, dock: pid_t) -> (() -> Void)? { nil }",
                  extract("func activeDisplays("), line("let clickQueue"), extract("func isPlainClick("), extract("final class DockClicks {"), """
// Events go straight to the handler: nothing is posted, and the real Dock is not involved.
let guardian = DockClicks(), screen = CGDisplayBounds(CGMainDisplayID())
guard activeDisplays().contains(where: { $0.bounds == screen }) else { print("skipped: no display is awake"); exit(0) }
let icon = CGPoint(x: screen.minX + 200, y: screen.maxY - 30)
var acted = 0, slow = 0.0, here = true
guardian.takeOver = { _, _ in Thread.sleep(forTimeInterval: slow); return here ? { acted += 1 } : nil }
/// Presses, drags and lets go. True: the Dock sees the button come up elsewhere and we act once. False: it sees the click unchanged.
func click(hold: Double = 0, drag: CGFloat = 0, back: Bool = false, _ down: CGEventFlags = [], up: CGEventFlags = []) -> Bool {
    func event(_ type: CGEventType, _ p: CGPoint, _ flags: CGEventFlags) -> CGPoint {
        let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .left)!
        e.flags = flags
        guardian.handle(type, e)
        assert(e.type == type && e.flags == flags)
        return e.location
    }
    let before = acted, moved = CGPoint(x: icon.x + drag, y: icon.y), end = back ? icon : moved
    assert(event(.leftMouseDown, icon, down) == icon)
    if drag > 0 { assert(event(.leftMouseDragged, moved, down) == moved) }
    if hold > 0 { Thread.sleep(forTimeInterval: hold) }
    let up = event(.leftMouseUp, end, up)
    clickQueue.sync {}
    assert(acted - before == (up == end ? 0 : 1))
    if up != end { assert(up == CGPoint(x: screen.midX, y: screen.midY)) }
    return up != end
}
assert(click() && click() && click(hold: 0.1) && click(drag: 2))
slow = 0.03; assert(click())                                      // a tap on the trackpad: the answer comes after the release
slow = 0.3; assert(!click()); slow = 0                            // the app hangs: as usual, and no late surprise
here = false; assert(!click()); here = true                       // no window here
assert(!click(hold: 0.4))                                         // the Dock opens its menu
assert(!click(drag: 5) && !click(drag: 5, back: true))            // rearranging icons
for key: CGEventFlags in [.maskCommand, .maskAlternate, .maskControl, .maskShift, .maskSecondaryFn] {
    assert(!click(key, up: key) && !click(up: key))
}
assert(click(.maskAlphaShift, up: .maskAlphaShift))               // caps lock changes nothing
// A release without a press, for example when the button went down before DockTwin started.
let lone = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: icon, mouseButton: .left)!
guardian.handle(.leftMouseUp, lone)
assert(lone.location == icon)
""")

    def test_activation_record(self):
        run_swift("import Foundation", extract("func activationRecord("), """
let record = activationRecord(for: 0x12345678)
assert(record.count == 248)
record.withUnsafeBytes { bytes in
    assert(bytes.loadUnaligned(fromByteOffset: 4, as: UInt32.self) == 248)
    for offset in [16, 24, 32, 40] {  // screen and window coordinates must both miss the content
        assert(bytes.loadUnaligned(fromByteOffset: offset, as: Double.self) == -1_000_000)
    }
    assert(bytes.loadUnaligned(fromByteOffset: 56, as: UInt32.self) == 0)  // no modifier keys
    assert(bytes.loadUnaligned(fromByteOffset: 60, as: CGWindowID.self) == 0x12345678)
}
""")

    def test_settle(self):
        run_swift(extract("protocol Placeable {"), extract("func settle("), """
import Foundation
// Behaves as measured: until the app notices the move, it limits the height to the display the window came from.
let old = CGRect(x: 0, y: 0, width: 1280, height: 800), new = CGRect(x: -1600, y: 0, width: 1600, height: 900)
let area = CGRect(x: -1600, y: 30, width: 1600, height: 800)
var raised: [String] = [], waited = 0
final class Window: Placeable {
    let name: String
    var frame: CGRect, noticed = false, movable = true, answers = true, least = CGSize.zero, step: CGFloat = 1, home: CGRect?
    init(_ name: String, _ frame: CGRect) { self.name = name; self.frame = frame }
    func current() -> CGRect? { answers ? frame : nil }
    func move(to p: CGPoint) { if movable { frame.origin = p } }
    func resize(to s: CGSize) {
        let height = min(s.height, (noticed ? new : old).maxY - frame.minY)
        frame.size = CGSize(width: max(least.width, (s.width / step).rounded(.down) * step), height: max(least.height, (height / step).rounded(.down) * step))
    }
    func raise() { raised.append(name); if let h = home { frame = h; home = nil } }
}
func go(_ list: [(Window, CGRect)]) {
    raised = []; waited = 0
    settle(list.map { ($0.0, $0.1) }, in: area) { ms in waited += ms; list.forEach { $0.0.noticed = $0.0.frame.minX < 0 } }
}
let small = CGRect(x: 100, y: 100, width: 500, height: 300), there = CGRect(x: -1400, y: 120, width: 500, height: 300)
let a = Window("a", small), b = Window("b", small)
go([(a, there), (b, there)])
assert(a.frame == there && b.frame == there && raised == ["a", "b"] && waited == 0)       // the usual case: no waiting, the last one in front
let full = Window("full", CGRect(x: 0, y: 30, width: 1280, height: 770))
go([(full, area)])
assert(full.frame == area && waited == 30, "\\(full.frame) \\(waited)")                    // taller display: once more after the app noticed
let grid = (0..<10).map { _ in Window("grid", small) }
grid.forEach { $0.step = 7 }
go(grid.map { ($0, there) })
assert(waited <= 210 && grid.allSatisfy { $0.frame.origin == there.origin })               // waits for all together, not one after the other
let stuck = Window("stuck", small)
stuck.movable = false
go([(stuck, CGRect(x: -1400, y: 120, width: 300, height: 200))])
assert(stuck.frame == small && raised == ["stuck"])                                        // does not move: keeps its size, too
let gone = Window("gone", small), last = Window("last", small)
gone.answers = false
go([(gone, there), (last, there)])
assert(gone.frame == small && last.frame == there && raised == ["last"])                   // closed meanwhile or the app hangs: not waited for
let large = Window("large", CGRect(x: 0, y: 30, width: 1700, height: 500))
large.least = CGSize(width: 1700, height: 400)
go([(large, CGRect(x: -1500, y: 200, width: 1600, height: 500))])
assert(large.frame == CGRect(x: -1600, y: 200, width: 1700, height: 500))                  // minimum size: the title bar stays reachable
let back = Window("back", small)
back.home = small
go([(back, there)])
assert(back.frame == there)                                                                // came out of the Dock at its old place
""")

    def test_carried(self):
        run_swift(extract("func carried("), """
import Foundation
// Free areas without menu bar and Dock, counted from the top left. The second display is left of the first and higher up.
let a = CGRect(x: 0, y: 40, width: 1280, height: 700), b = CGRect(x: -1920, y: -170, width: 1920, height: 1050)
func go(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, back: Bool = false) -> CGRect {
    carried(CGRect(x: x, y: y, width: w, height: h), from: back ? b : a, to: back ? a : b)
}
// Same size, same place in proportion: corners stay corners, the middle stays the middle.
assert(go(0, 40, 400, 300) == CGRect(x: -1920, y: -170, width: 400, height: 300))
assert(go(880, 440, 400, 300) == CGRect(x: -400, y: 580, width: 400, height: 300))
assert(go(440, 240, 400, 300) == CGRect(x: -1160, y: 205, width: 400, height: 300))
// Too large: shrinks to the free area and never sticks out.
assert(go(-1920, -170, 1500, 900, back: true) == a)
assert(go(-1500, 0, 1500, 500, back: true).width == 1280)
// Filled its display (zoomed, tiled): fills the new one the same way, larger or smaller.
assert(go(0, 40, 1280, 700) == b)
assert(go(0, 40, 640, 700) == CGRect(x: -1920, y: -170, width: 640, height: 1050))
assert(go(-1920, -170, 1920, 1050, back: true) == a)
// macOS leaves narrow margins when it tiles windows. Filling with margins still counts and keeps them.
assert(go(8, 48, 1264, 684) == b.insetBy(dx: 8, dy: 8) && go(-1912, -162, 1904, 1034, back: true) == a.insetBy(dx: 8, dy: 8))
assert(go(8, 48, 620, 684).height == 1034 && go(8, 48, 620, 684).width == 620)
assert(go(-5, 40, 1290, 700) == b)                                        // sticking out a little does not carry over
assert(go(60, 100, 1160, 580).size == CGSize(width: 1160, height: 580))   // just large, not filling
// Partly outside before: completely inside afterwards.
for r in [go(-300, 700, 400, 300), go(1200, -100, 400, 300), go(3000, 3000, 400, 300)] { assert(b.contains(r)) }
// Whole points only, no blurry windows.
let odd = go(333, 77, 411, 301)
assert(odd.minX == odd.minX.rounded() && odd.minY == odd.minY.rounded())
""")


if __name__ == "__main__":
    unittest.main()
