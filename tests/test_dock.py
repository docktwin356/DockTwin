"""Exercise the actual pure Swift policies without opening a Dock or needing AX."""
import pathlib
import shutil
import subprocess
import unittest

SOURCE = (pathlib.Path(__file__).parents[1] / "Sources/DockTwin.swift").read_text()


def extract(marker):
    start = SOURCE.index(marker)
    return SOURCE[start:SOURCE.index("\n}", start) + 2]


def line(marker):
    start = SOURCE.index(marker)
    return SOURCE[start:SOURCE.index("\n", start)]


def run_swift(*parts):
    code = "import CoreGraphics\n" + "\n".join(parts)
    subprocess.run(["swift", "-"], input=code, text=True, check=True, timeout=90)


@unittest.skipUnless(shutil.which("swift"), "Swift required")
class DockTests(unittest.TestCase):
    def test_display_and_fallback_policies(self):
        run_swift(extract("func mirrorTargets("), extract("struct SourceHold {"), extract("struct DockDisplayHold {"), """
let screens: [UInt32] = [1,2,3]
assert(mirrorTargets([1], real: nil, selected: 1, all: true).isEmpty)
assert(mirrorTargets(screens, real: 2, selected: nil, all: true) == [1,3])
assert(mirrorTargets(screens, real: nil, selected: 3, all: false) == [3])
assert(mirrorTargets(screens, real: 1, selected: 1, all: false) == [2])
assert(mirrorTargets(screens, real: 99, selected: 4, all: true) == [2,3])
// Automatic avoids the menu bar display unless the real Dock left no other choice.
assert(mirrorTargets(screens, real: 3, selected: nil, all: false) == [2])
assert(mirrorTargets(screens, real: 2, selected: nil, all: false) == [3])
assert(mirrorTargets([1,2], real: 2, selected: nil, all: false) == [1])
assert(mirrorTargets(screens, real: 3, selected: 9, all: false) == [2])
// Without Accessibility an explicit choice counts, also for the menu bar display.
assert(mirrorTargets(screens, real: nil, selected: 1, all: false) == [1])
assert(mirrorTargets(screens, real: nil, selected: nil, all: false) == [2])

var policy = SourceHold()
assert(!policy.hold(gotReal: false, trusted: true))
assert(!policy.hold(gotReal: true, trusted: true))
for _ in 1...4 { assert(policy.hold(gotReal: false, trusted: true)) }
assert(!policy.hold(gotReal: false, trusted: true))
assert(!policy.hold(gotReal: true, trusted: true))
assert(!policy.hold(gotReal: false, trusted: false))

var place = DockDisplayHold()
assert(place.update(nil, displays: screens, trusted: true) == nil)
assert(place.update(2, displays: screens, trusted: true) == 2)
for _ in 1...4 { assert(place.update(nil, displays: screens, trusted: true) == 2) }
assert(place.update(nil, displays: screens, trusted: true) == nil)
assert(place.update(3, displays: screens, trusted: true) == 3)
assert(place.update(nil, displays: screens, trusted: false) == nil)
// The Dock's display was unplugged: macOS moves the Dock to the menu bar display, so no copy goes there.
assert(place.update(3, displays: screens, trusted: true) == 3)
let moved = place.update(nil, displays: [1,2], trusted: true)
assert(moved == 1)
assert(mirrorTargets([1,2], real: moved, selected: 1, all: false) == [2])
""")

    def test_real_dock_display(self):
        run_swift(line("let dockReach:"), extract("func dockDisplay("), """
func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }
let stacked: [(id: UInt32, bounds: CGRect)] = [(1, r(0,0,1000,800)), (2, r(0,800,1000,800))]
assert(dockDisplay(r(200,730,600,65), orientation: "bottom", displays: stacked) == 1)   // shown on the upper one
assert(dockDisplay(r(200,802,600,65), orientation: "bottom", displays: stacked) == 1)   // hidden, just below its edge
assert(dockDisplay(r(200,1530,600,65), orientation: "bottom", displays: stacked) == 2)
assert(dockDisplay(r(200,1602,600,65), orientation: "bottom", displays: stacked) == 2)
let row: [(id: UInt32, bounds: CGRect)] = [(1, r(0,0,1000,800)), (2, r(1000,0,1000,800))]
assert(dockDisplay(r(1200,730,600,65), orientation: "bottom", displays: row) == 2)
assert(dockDisplay(r(5,100,65,600), orientation: "left", displays: row) == 1)
assert(dockDisplay(r(-67,100,65,600), orientation: "left", displays: row) == 1)
assert(dockDisplay(r(1930,100,65,600), orientation: "right", displays: row) == 2)
assert(dockDisplay(r(2002,100,65,600), orientation: "right", displays: row) == 2)
assert(dockDisplay(r(0,0,10,10), orientation: "bottom", displays: []) == nil)
// Right after a new arrangement the Dock may still report its old place, far from every edge: no answer.
assert(dockDisplay(r(200,1530,600,65), orientation: "bottom", displays: row) == nil)
assert(dockDisplay(r(-400,100,65,600), orientation: "left", displays: row) == nil)
""")

    def test_pointer_guard(self):
        run_swift(line("let edgeStop:"), extract("struct EdgeZone {"), extract("func edgeZones("), extract("func edgeStopPoint("), """
let displays: [(id: UInt32, bounds: CGRect)] = [
    (1, CGRect(x: 0, y: 0, width: 1000, height: 800)), (2, CGRect(x: 1000, y: 0, width: 1000, height: 800)),
    (3, CGRect(x: 2000, y: 0, width: 1000, height: 800)), (4, CGRect(x: 1000, y: 800, width: 500, height: 800))]
let zones = edgeZones([2,3], displays: displays)
assert(edgeStopPoint(CGPoint(x: 500, y: 799), zones: zones) == nil)                          // real Dock's display
assert(edgeStopPoint(CGPoint(x: 1800, y: 799), zones: zones) == CGPoint(x: 1800, y: 797))
assert(edgeStopPoint(CGPoint(x: 2500, y: 799), zones: zones) == CGPoint(x: 2500, y: 797))    // every copy is guarded
assert(edgeStopPoint(CGPoint(x: 1200, y: 799), zones: zones) == nil)                         // way down to display 4
assert(edgeStopPoint(CGPoint(x: 2500, y: 400), zones: zones) == nil)
assert(edgeStopPoint(CGPoint(x: 2500, y: 799), zones: []) == nil)
""")

    def test_windows_placed_by_the_user(self):
        run_swift(extract("struct PlacedWindows {"), """
func at(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 400, _ h: CGFloat = 300) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }
var w = PlacedWindows()
w.note([1: at(0,0), 2: at(500,0)], mouseDown: false, dragged: nil, others: [])
assert(!w.contains(1) && !w.contains(2))                         // just opened
w.note([1: at(0,600), 2: at(500,0)], mouseDown: false, dragged: nil, others: [])
assert(w.contains(1) && !w.contains(2))                          // moved by the user
w.note([1: at(0,0,1000,900), 2: at(500,0)], mouseDown: false, dragged: nil, others: [])
assert(!w.contains(1))                                           // zoomed or tiled: keep it clear again
w.note([1: at(0,0,1000,950), 2: at(500,80)], mouseDown: true, dragged: nil, others: [2])
assert(w.contains(1) && !w.contains(2))                          // resized with the mouse; 2 was moved by DockTwin
// macOS moves windows when displays change. That is not the user, and the old exception does not travel along.
w.screensChanged()
w.note([1: at(0,300,1000,950)], mouseDown: false, dragged: nil, others: [1])
assert(!w.contains(1))
w.note([1: at(0,0,1000,950)], mouseDown: false, dragged: nil, others: [1])
assert(w.contains(1))                                            // back where the user had put it
// Hidden, minimized or on another Space: not in the list, but still where the user had put it.
w.note([:], mouseDown: false, dragged: nil, others: [])
assert(!w.contains(1))
w.note([1: at(0,0,1000,950)], mouseDown: false, dragged: nil, others: [])
assert(w.contains(1))
w.note([:], mouseDown: false, dragged: nil, others: [])
w.note([1: at(0,20,1000,950)], mouseDown: false, dragged: nil, others: [])
assert(!w.contains(1))                                           // came back somewhere else
// Switching Spaces slides all windows sideways and macOS reports every step. That is not the user.
func slid(_ dx: CGFloat) -> [Int: CGRect] { [4: at(dx,500), 5: at(300 + dx,0)] }
w.note([4: at(0,400), 5: at(300,0)], mouseDown: false, dragged: nil, others: [])
for step in [slid(0), slid(-200), slid(-900), [:], slid(0)] { w.note(step, mouseDown: false, dragged: nil, others: []) }
assert(w.contains(4) && !w.contains(5))                          // away and back at once: 4 was moved down before, 5 never
for step in [slid(-200), slid(-900), [:], slid(-900), slid(-200), slid(0)] { w.note(step, mouseDown: false, dragged: nil, others: []) }
assert(w.contains(4) && !w.contains(5))                          // slid back in
w.note(slid(80), mouseDown: false, dragged: 4, others: [])
assert(w.contains(4) && !w.contains(5))                          // dragged along the dock
// Zoomed and back: the place the user had chosen still counts, the zoomed one does not.
w.note([4: at(0,0,1000,900)], mouseDown: false, dragged: nil, others: [])
assert(!w.contains(4))
w.note(slid(80), mouseDown: false, dragged: nil, others: [])
assert(w.contains(4))
// Windows closed long ago are forgotten.
for i in 10...300 {
    w.note([i: at(0,0)], mouseDown: false, dragged: nil, others: [])
    w.note([i: at(0,200)], mouseDown: false, dragged: nil, others: [])
}
w.note([10: at(0,200), 300: at(0,200)], mouseDown: false, dragged: nil, others: [])
assert(!w.contains(10) && w.contains(300))
""")

    def test_tiled_windows_are_kept_clear(self):
        keeper = SOURCE[SOURCE.index("final class WindowKeeper {"):SOURCE.index("    func fix(pid:")]
        run_swift("import AppKit", line("struct SeenWindow {"), line("func coversDisplay("), extract("func tiledToBottom("),
                  extract("struct PlacedWindows {"), line("var mouseHeld: "), keeper.replace("AXIsProcessTrusted()", "true"), """
    var calls = 0, answers = true                                // no real window is touched
    func fix(pid: pid_t, bounds: CGRect, topY: CGFloat, limit: CGFloat, displayBottom: CGFloat) -> Bool { calls += 1; return answers }
}
// Right half and bottom left quarter of a second display, without and with the gaps macOS can leave around tiles.
let side = CGRect(x: -1920, y: -124, width: 1920, height: 1080)
func tiled(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Bool {
    tiledToBottom(CGRect(x: x, y: y, width: w, height: h), display: side, top: -94)
}
assert(tiled(-960, -94, 960, 1050) && tiled(-1920, 431, 960, 525) && tiled(-952, -86, 944, 1034) && tiled(-1920, -94, 1920, 1050))
assert(!tiled(-960, -94, 960, 966) && !tiled(-1500, 431, 960, 525) && !tiled(-1920, 600, 960, 500) && !tiled(-960, -94, 960, 525))
guard let s = NSScreen.screens.first else { exit(0) }
let id = CGMainDisplayID(), db = CGDisplayBounds(id), top = db.minY + s.frame.maxY - s.visibleFrame.maxY
let half = CGRect(x: db.midX, y: top, width: db.width / 2, height: db.maxY - top)
func tick(_ k: WindowKeeper, _ b: CGRect, dragged: Int? = nil) {
    k.tick([SeenWindow(pid: 1, num: 7, bounds: b)], displayID: id, screen: s, reserved: 80, dragged: dragged, fix: true)
}
// Dragged to the side, and the last step macOS reported was a move without a new size: still tiled, not placed by hand.
let tile = WindowKeeper()
for b in [half.offsetBy(dx: -90, dy: 40), half, half, half] { tick(tile, b, dragged: 7) }
assert(tile.placed.contains(7) && tile.calls > 0)
// Pushed over the dock by hand: stays.
let hand = WindowKeeper(), free = CGRect(x: db.minX + 200, y: db.maxY - 330, width: 400, height: 300)
for b in [free.offsetBy(dx: 0, dy: -200), free, free, free] { tick(hand, b, dragged: 7) }
assert(hand.placed.contains(7) && hand.calls == 0)
// The app does not answer: try again later, but not on every tick and not forever.
let busy = WindowKeeper(); busy.answers = false
for _ in 0..<6 { tick(busy, half) }
assert(busy.calls == 1 && busy.gaveUp.isEmpty)
busy.retry[7]!.at = 0; busy.answers = true; tick(busy, half)
assert(busy.calls == 2 && busy.retry.isEmpty && busy.gaveUp.isEmpty)
let mute = WindowKeeper(); mute.answers = false
for _ in 0..<20 { mute.retry[7]?.at = 0; tick(mute, half) }
assert(mute.calls == 6 && mute.gaveUp[7] == half)
""")

    def test_dragged_window(self):
        run_swift("import Foundation", line("struct SeenWindow {"), extract("func draggedWindow("), """
let front = SeenWindow(pid: 1, num: 1, bounds: CGRect(x: 0, y: 0, width: 400, height: 300))
let back = SeenWindow(pid: 1, num: 2, bounds: CGRect(x: 200, y: 100, width: 400, height: 300))
func at(_ x: CGFloat, _ y: CGFloat, ago: Double = 0.1) -> Int? {
    draggedWindow([front, back], pointer: CGPoint(x: x, y: y), sinceDrag: ago)
}
assert(at(300, 200) == 1 && at(500, 200) == 2)           // the front one of two under the pointer
assert(at(100, 302) == 1)                                // resizing: the pointer is just outside the edge
assert(at(900, 900) == nil && at(300, 200, ago: 0.6) == nil)
assert(draggedWindow([front], pointer: nil, sinceDrag: 0) == nil)
""")

    def test_full_screen_spaces(self):
        run_swift("import Foundation", extract("func fullscreenUUIDs("), """
let spaces: [[String: Any]] = [
    ["Display Identifier": "A", "Current Space": ["type": NSNumber(value: 0)], "Spaces": [["type": 4]]],
    ["Display Identifier": "B", "Current Space": ["type": NSNumber(value: 4)]],
    ["Display Identifier": "C"], [:]]
assert(fullscreenUUIDs(spaces) == ["B"])            // a full-screen Space that is not in front does not count
assert(fullscreenUUIDs([]).isEmpty)
""")

    def test_edge_reveal(self):
        run_swift("import Foundation", line("let revealDelay:"), line("let hideDelay:"), extract("struct EdgeReveal {"), """
var e = EdgeReveal()
func at(_ now: Double, auto: Bool = true, inside: Bool = false, edge: Bool = false) -> Bool {
    e.update(autohide: auto, inside: inside, atEdge: edge, now: now)
}
assert(at(0, auto: false))
assert(!at(1))                                       // full screen begins: gone at once
assert(!at(2, edge: true) && !at(2.1))               // only brushed the edge
assert(!at(3, edge: true) && at(3.2, edge: true))    // stayed at the edge
assert(at(5, inside: true) && at(5.1) && at(5.2, inside: true))
assert(at(6) && !at(6.4))                            // left for good
assert(!at(7, inside: true) && !at(8, inside: true)) // hidden: passing over its place does not bring it back
assert(at(9, auto: false))                           // full screen ended: back at once
assert(at(10, inside: true) && at(10.1) && !at(10.5)) // begins under the pointer: stays until it leaves
// Automatic hiding was already on when the panel was created.
var fresh = EdgeReveal()
assert(!fresh.update(autohide: true, inside: false, atEdge: false, now: 0))
""")

    def test_panel_edge(self):
        run_swift(line("let edgeStop:"), line("let edgeReach:"), extract("func atPanelEdge("), """
let mac = CGRect(x: 0, y: 0, width: 1280, height: 832), ext = CGRect(x: -1920, y: -124, width: 1920, height: 1080)
func at(_ x: CGFloat, _ y: CGFloat, _ side: Int, of f: CGRect = ext) -> Bool {
    atPanelEdge(CGPoint(x: x, y: y), of: f, side: side, screens: [mac, ext])
}
assert(at(-1920, 300, 1) && !at(-1914, 300, 1))      // outer edge: the pointer stops there
assert(at(-6, 300, 2) && !at(-10, 300, 2))           // a display adjoins: it does not stop, so the zone is wider
assert(!at(-6, -50, 2) && at(-1, -50, 2))            // same edge, but nothing adjoins down here
assert(!at(1, 300, 2) && !at(-1920, 990, 1))         // pointer on the other display, pointer above
assert(at(-900, -124 + edgeStop, 0) && !at(-900, -110, 0))   // bottom: the edge guard stops it a little higher
assert(at(1279, 400, 2, of: mac) && at(0, 400, 1, of: mac))
""")

    def test_hover_rest(self):
        run_swift(line("func fourCC("), extract("struct HoverRest {"), """
assert(fourCC("DKDR") == 0x444B4452)
var r = HoverRest()
func t(_ key: String?, _ now: Double, _ delay: Double = 0.2) -> Bool { r.update(key, at: now, after: delay) }
assert(!t("a", 0) && !t("a", 0.1) && t("a", 0.2))          // resting long enough: once
assert(!t("a", 0.3) && !t("a", 9))                         // and not again
assert(!t("b", 9.1) && !t("c", 9.2) && !t("c", 9.3) && t("c", 9.4))     // passing over b shows nothing
assert(!t(nil, 9.5) && !t(nil, 20))                        // beside the icons
assert(!t("c", 20.1) && t("c", 20.3))                      // came back
assert(t("d", 21, 0))                                      // no waiting time set in DockDoor
// Clicked, menu opened or a file dragged over it: nothing until the pointer leaves the icon.
assert(!t("e", 30))
r.skip("e")
assert(!t("e", 30.2) && !t("e", 40))
assert(!t(nil, 41) && !t("e", 42) && t("e", 42.2))
// The click can be over before the first look at the pointer.
r.skip("f")
assert(!t("f", 50) && !t("f", 51))
// The waiting time is looked up once per icon, however long the pointer rests there. Without DockDoor it never ends.
var asked = 0
func never() -> Double { asked += 1; return .infinity }
_ = r.update(nil, at: 60, after: never())
for i in 0..<50 { assert(!r.update("f", at: 61 + Double(i) / 10, after: never())) }
assert(asked == 1)
""")

    def test_menu_corner(self):
        run_swift(line("let menuGap:"), line("let menuInset:"), extract("func menuCorner("), extract("func menuLimit("), """
let icon = CGRect(x: 100, y: 200, width: 50, height: 50), menu = CGSize(width: 160, height: 300)
// Where the menu ends up on the screen: macOS starts it a little above the given point.
func shown(_ side: Int) -> CGRect {
    let p = menuCorner(side: side, icon: icon, menu: menu)
    return CGRect(x: p.x, y: p.y + menuInset - menu.height, width: menu.width, height: menu.height)
}
assert(shown(0).minY == icon.maxY + menuGap && shown(0).minX == icon.midX)
let big = CGRect(x: -1600, y: -1080, width: 144, height: 144)
assert(menuLimit(side: 0, icon: big) == -932)
assert(menuLimit(side: 1, icon: big) == nil && menuLimit(side: 2, icon: big) == nil)
assert(shown(1).minX == icon.maxX + menuGap && shown(1).midY == icon.midY)
assert(shown(2).maxX == icon.minX - menuGap && shown(2).midY == icon.midY)
""")

    def test_late_folder_lists(self):
        run_swift(extract("func stillWanted("), """
assert(stillWanted(after: 5, click: 5.1, key: 900))       // nothing happened since the click that asked for the list
// A click just now may have answered the question macOS asks. An earlier one was for something else.
assert(stillWanted(after: 5, click: 0.2, key: 900))
assert(!stillWanted(after: 5, click: 3, key: 900))
assert(!stillWanted(after: 5, click: 5.1, key: 0.2))
assert(!stillWanted(after: 31, click: 40, key: 900))
""")

    def test_compact_layout(self):
        run_swift(line("let compactGap:"), extract("func compactLayout("), """
let f = CGRect(x: -1920, y: 25, width: 1921, height: 1055)
for side in 0...2 { for count in [1, 7, 20, 60, 200] { for tile in [CGFloat(32), 43.5, 80] {
    guard let (frame, slot) = compactLayout(in: f, side: side, tile: tile, count: count) else { assert(count == 200); continue }
    assert(f.contains(frame) && slot <= tile + compactGap)
    assert((side == 0 ? frame.minX : frame.minY) == (side == 0 ? frame.minX : frame.minY).rounded())
} } }
assert(compactLayout(in: f, side: 0, tile: 48, count: 0) == nil)
assert(compactLayout(in: f, side: 1, tile: 48, count: 3)!.slot == 52)
""")

    def test_magnification(self):
        """Compared with the real Dock: 28 apps, two separators and the Trash, measured on a display 1280 pt wide."""
        run_swift(line("let magnifySlots:"), line("let largestTile:"), extract("func fittingTile("),
                  extract("func magnifiedTile("), extract("func edgeShift("), """
func near(_ a: CGFloat, _ b: CGFloat, _ by: CGFloat) -> Bool { abs(a - b) < by }
// At rest: the chosen size, or as large as fits next to each other.
let units: CGFloat = 0.21 + 29 * 1.05 + 2 * 0.4725
assert(fittingTile(64, length: 5000, units: units) == 64)
assert(near(units * fittingTile(64, length: 1280, units: units), 1216, 0.5))        // width of the real bar
assert(fittingTile(64, length: 1280, units: 500) == 16)
// Under the pointer the copy grows by the same factor as the real Dock on its smaller display ...
let real = fittingTile(64, length: 1280, units: units), here = fittingTile(64, length: 1920, units: units)
let big = magnifiedTile(here, large: 78, real: real)
assert(near(big / here, 78 / real, 0.0001) && big > 115)
assert(magnifiedTile(80, large: 78, real: 64) == 97.5)                              // a size of its own for this display
// ... never less than the setting says, never beyond what macOS offers, and nothing shrinks.
assert(magnifiedTile(64, large: 78, real: 64) == 78 && magnifiedTile(real, large: 78, real: here) == 78)
assert(magnifiedTile(60, large: 100, real: 20) == 128 && magnifiedTile(64, large: 40, real: 64) == 64)

// Left edges of the icons for a pointer at the left end, in the middle, beside a separator and at the right end.
let slot: CGFloat = 40.5015
var rest: [CGFloat] = [34.502]
for i in 0...30 { rest.append(rest[i] + (i == 26 || i == 29 ? 18.226 : slot)) }
let measured: [(pointer: CGFloat, left: [Int: CGFloat])] = [
    (34.502, [0: 34.502, 1: 113.156, 2: 181.587, 3: 232.311, 4: 272.813, 30: 1281.302]),
    (611.774, [0: -41.804, 12: 449.976, 13: 514.472, 14: 591.441, 15: 671.111, 16: 742.988, 17: 798.664, 30: 1281.302]),
    (1188, [0: -41.804, 25: 970.736, 26: 1014.044, 27: 1039.088, 28: 1107.072, 29: 1185.559, 30: 1221.629]),
    (1245.499, [0: -41.804, 26: 1011.237, 27: 1029.463, 28: 1073.107, 29: 1134.246, 30: 1166.844, 31: 1245.498])]
for m in measured { for (i, x) in m.left {
    assert(near(rest[i] + (80 - slot) * edgeShift((rest[i] - m.pointer) / slot), x, 0.02), "icon \\(i), pointer \\(m.pointer)")
} }
""")


if __name__ == "__main__":
    unittest.main()
