// DockTwin – a second macOS Dock for your second display.
// It mirrors the real Dock (same items, order, separators, running dots, badges,
// minimized windows) with real Liquid Glass, magnification, labels, bouncing,
// auto-hide in full screen and window avoidance.
//
// https://github.com/docktwin356/DockTwin  ·  MIT License
//
// Comments in this file are partly German: DockTwin started as "ZweitDock".

import AppKit
import QuartzCore
import ApplicationServices
import ServiceManagement
import Carbon.HIToolbox

// MARK: - Einstellungen

let appVersion            = "1.4.1"
let repoURL               = URL(string: "https://github.com/docktwin356/DockTwin")!
let appDomain             = Bundle.main.bundleIdentifier ?? "io.github.docktwin356"
// Maße wie das echte Dock, dort gemessen am 19.12.2026 (Symbolgröße 43 und 56): alles wächst mit der Symbolgröße.
let defaultTile: CGFloat  = 64      // so groß ist das echte Dock, solange niemand die Größe verstellt hat
let bottomGap: CGFloat    = 5       // Glas-Abstand zum unteren Bildschirmrand
let iconGapK: CGFloat     = 0.05    // Abstand zwischen Symbolen
let sepSlotK: CGFloat     = 0.4725  // Breite eines Trennstrichs samt Rand
let endPadK: CGFloat      = 0.105   // Innenrand links/rechts im Glas
let iconLiftK: CGFloat    = 0.17    // Symbol-Unterkante über Glas-Unterkante (Platz für den Punkt)
let iconTopPadK: CGFloat  = 0.17    // Glas-Oberkante über Symbol-Oberkante
let edgeStop: CGFloat     = 3       // so weit vor dem unteren Rand hält der Zeiger an (siehe EdgeGuard)
let edgeReach: CGFloat    = 3.5     // ab hier gilt der Zeiger als „am unteren Rand“
let labelSpace: CGFloat   = 48      // Platz über dem Symbol für das Namensschild
let magnifySlots: CGFloat = 3.0     // Reichweite der Vergrößerung in Symbolbreiten
let bouncePeriod: Double  = 0.62    // Dauer eines Hüpfers
let windowMargin: CGFloat = 4       // Fenster enden so weit über dem Glas
let revealDelay: Double   = 0.12    // Ausgeblendet: so lange am unteren Rand, dann erscheint das Dock
let hideDelay: Double     = 0.35    // Ausgeblendet-Modus: so lange nach dem Verlassen, dann verschwindet es
let holdDelay: Double     = 0.6     // so lange gedrückt halten öffnet das Menü

/// English by default, German when the Mac's first language is German.
let isGerman = (Locale.preferredLanguages.first ?? "en").hasPrefix("de")
func L(_ en: String, _ de: String) -> String { isGerman ? de : en }

let logURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DockTwin.log")
func log(_ s: String) {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let line = "[\(f.string(from: Date()))] \(s)\n"
    print(line, terminator: "")
    fflush(stdout)
    guard let data = line.data(using: .utf8) else { return }
    if let h = try? FileHandle(forWritingTo: logURL) {
        // keep the log small: start over above 1 MB
        if (try? h.seekToEnd()) ?? 0 > 1_000_000 { try? h.truncate(atOffset: 0) }
        try? h.write(contentsOf: data); try? h.close()
    } else {
        try? data.write(to: logURL)
    }
}

// MARK: - Bedienungshilfen-Helfer

func axCopy(_ el: AXUIElement, _ attr: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success ? v : nil
}

func axPoint(_ el: AXUIElement, _ attr: String) -> CGPoint? {
    guard let v = axCopy(el, attr), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
    var p = CGPoint.zero
    return AXValueGetValue(v as! AXValue, .cgPoint, &p) ? p : nil
}

func axSize(_ el: AXUIElement, _ attr: String) -> CGSize? {
    guard let v = axCopy(el, attr), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
    var s = CGSize.zero
    return AXValueGetValue(v as! AXValue, .cgSize, &s) ? s : nil
}

func axSetPoint(_ el: AXUIElement, _ attr: String, _ point: CGPoint) {
    var p = point
    if let v = AXValueCreate(.cgPoint, &p) { AXUIElementSetAttributeValue(el, attr as CFString, v) }
}

func axSetSize(_ el: AXUIElement, _ attr: String, _ size: CGSize) {
    var s = size
    if let v = AXValueCreate(.cgSize, &s) { AXUIElementSetAttributeValue(el, attr as CFString, v) }
}

func axPress(_ el: AXUIElement?) -> Bool {
    guard let el = el, AXIsProcessTrusted() else { return false }
    return AXUIElementPerformAction(el, kAXPressAction as CFString) == .success
}

/// Holt eine laufende App nach vorn, auch wenn sie ausgeblendet ist.
func openApp(_ app: NSRunningApplication) {
    guard let u = app.bundleURL else { return }
    let cfg = NSWorkspace.OpenConfiguration()
    cfg.activates = true
    NSWorkspace.shared.openApplication(at: u, configuration: cfg, completionHandler: nil)
}

// MARK: - Modell

enum Kind { case app, folder, file, trash, separator, minimized }

struct Spec {
    var id: String
    var kind: Kind
    var url: URL?
    var bundleID: String?
    var title: String
    var running: Bool
    var badge: String?
    var ax: AXUIElement? = nil       // Element im echten Dock
    var owner: URL? = nil            // bei minimierten Fenstern: die App
}

final class Entry {
    let id: String
    var kind: Kind
    var url: URL?
    var bundleID: String?
    var title: String
    var running: Bool
    var badge: String?
    var ax: AXUIElement?
    var owner: URL?
    var hiddenApp = false
    var presence: CGFloat = 1          // 0…1, für Ein-/Ausblenden
    var target: CGFloat = 1
    var bounceStart: CFTimeInterval?
    var bounceEnd: CFTimeInterval?
    var flashUntil: CFTimeInterval = 0 // kurzes Abdunkeln nach einem Tipp
    var renderedKey = ""
    var restImage: CGImage?            // genau in Ruhegröße gezeichnet (scharf)
    var bigImage: CGImage?             // für die Vergrößerung
    var showingBig: Bool?
    var size: CGFloat = 0
    var slotX: CGFloat = 0             // Bildschirmkoordinaten
    var slotW: CGFloat = 0
    var iconRect = CGRect.zero         // Bildschirmkoordinaten
    let icon = CALayer(), dark = CALayer(), darkMask = CALayer(), dot = CALayer()
    let badgeBG = CALayer(), badgeText = CATextLayer(), line = CALayer()

    init(_ s: Spec) {
        id = s.id; kind = s.kind; url = s.url; bundleID = s.bundleID
        title = s.title; running = s.running; badge = s.badge; ax = s.ax; owner = s.owner
    }
}

func sepSpec(_ n: Int) -> Spec {
    Spec(id: "sep\(n)", kind: .separator, url: nil, bundleID: nil, title: "", running: false, badge: nil)
}

let trashSpec = Spec(id: "trash", kind: .trash, url: nil, bundleID: nil, title: L("Trash", "Papierkorb"), running: false, badge: nil)

var trashURL: URL { URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".Trash") }

func trashIsFull() -> Bool {
    if let v = dockPref("trash-full") as? NSNumber { return v.boolValue }   // so weiß es das echte Dock
    let c = (try? FileManager.default.contentsOfDirectory(atPath: trashURL.path)) ?? []
    return c.contains { $0 != ".DS_Store" }
}

var bundleIDCache: [String: String] = [:]
func bundleID(for url: URL) -> String? {
    let p = url.path
    if let b = bundleIDCache[p] { return b.isEmpty ? nil : b }
    let b = Bundle(url: url)?.bundleIdentifier
    bundleIDCache[p] = b ?? ""
    return b
}

func setPrivateInt(_ o: AnyObject, _ name: String, _ v: Int) {
    typealias F = @convention(c) (AnyObject, Selector, Int) -> Void
    let sel = Selector(name)
    guard let m = class_getInstanceMethod(type(of: o), sel) else { return }
    unsafeBitCast(method_getImplementation(m), to: F.self)(o, sel, v)
}

func dockPref(_ key: String) -> Any? {
    CFPreferencesCopyAppValue(key as CFString, "com.apple.dock" as CFString)
}

// MARK: - Einträge aus dem echten Dock entfernen

/// Wo ein Eintrag in den Dock-Einstellungen steht (fest im Dock, rechte Seite oder „zuletzt benutzt“).
func dockTile(kind: Kind, url: URL?, bundleID bid: String?) -> (key: String, index: Int)? {
    guard kind == .app || kind == .folder || kind == .file, bid != "com.apple.finder" else { return nil }
    func path(_ u: URL) -> String { u.isFileURL ? u.standardizedFileURL.path : u.absoluteString }
    var sameApp: (key: String, index: Int)?
    for key in ["persistent-apps", "persistent-others", "recent-apps"] {
        guard let tiles = dockPref(key) as? [Any] else { continue }
        for (i, t) in tiles.enumerated() {
            guard let data = (t as? [String: Any])?["tile-data"] as? [String: Any] else { continue }
            if let d = (data["file-data"] ?? data["url"]) as? [String: Any], let s = d["_CFURLString"] as? String,
               let u = s.contains("://") ? URL(string: s) : URL(fileURLWithPath: s),
               let want = url, path(u) == path(want) { return (key, i) }
            if kind == .app, let b = bid, sameApp == nil, data["bundle-identifier"] as? String == b { sameApp = (key, i) }
        }
    }
    return sameApp
}

/// Nimmt den Eintrag aus den Dock-Einstellungen. Das echte Dock liest sie erst nach einem Neustart neu.
func removeDockTile(_ tile: (key: String, index: Int)) -> Bool {
    let dock = "com.apple.dock" as CFString
    guard var tiles = dockPref(tile.key) as? [Any], tiles.indices.contains(tile.index) else { return false }
    tiles.remove(at: tile.index)
    CFPreferencesSetAppValue(tile.key as CFString, tiles as CFArray, dock)
    return CFPreferencesAppSynchronize(dock)
}

/// Trägt eine App fest ins Dock ein, wie „Im Dock behalten“. Aus „zuletzt benutzt“ kommt sie dabei heraus.
func addDockTile(url: URL, bundleID bid: String?, title: String) -> Bool {
    let dock = "com.apple.dock" as CFString
    if let t = dockTile(kind: .app, url: url, bundleID: bid) {
        if t.key == "persistent-apps" { return false }
        guard removeDockTile(t) else { return false }
    }
    var data: [String: Any] = ["file-data": ["_CFURLString": url.absoluteString, "_CFURLStringType": 15] as [String: Any],
                               "file-label": title]
    if let b = bid { data["bundle-identifier"] = b }
    let tiles = (dockPref("persistent-apps") as? [Any] ?? []) + [["tile-data": data, "tile-type": "file-tile"] as [String: Any]]
    CFPreferencesSetAppValue("persistent-apps" as CFString, tiles as CFArray, dock)
    return CFPreferencesAppSynchronize(dock)
}

// MARK: - Papierkorb entleeren

func menuTitleKey(_ s: String) -> String {
    s.trimmingCharacters(in: CharacterSet(charactersIn: "….").union(.whitespaces)).lowercased()
}

/// So heißt „Papierkorb entleeren“ im echten Dock, in allen Sprachen. Nur ein Eintrag mit genau diesem Namen wird gedrückt.
let emptyTrashTitles: Set<String> = {
    var out: Set<String> = ["empty trash", "papierkorb entleeren"]
    let res = "/System/Library/CoreServices/Dock.app/Contents/Resources/"
    for dir in (try? FileManager.default.contentsOfDirectory(atPath: res)) ?? [] where dir.hasSuffix(".lproj") {
        if let t = NSDictionary(contentsOfFile: res + dir + "/DockMenus.strings")?["EMPTY_TRASH"] as? String {
            out.insert(menuTitleKey(t))
        }
    }
    if let table = NSDictionary(contentsOfFile: res + "DockMenus.loctable") as? [String: Any] {
        for case let lang as [String: Any] in table.values {
            if let t = lang["EMPTY_TRASH"] as? String { out.insert(menuTitleKey(t)) }
        }
    }
    return out
}()

/// Wählt „Papierkorb entleeren“ im Menü des echten Docks. Die Rückfrage kommt wie gewohnt vom Finder.
func emptyTrash(_ trash: AXUIElement) -> Bool {
    let shown = AXUIElementPerformAction(trash, "AXShowMenu" as CFString)
    guard shown == .success || shown == .cannotComplete else { return false }   // beim zweiten kann das Menü trotzdem offen sein
    let end = Date().addingTimeInterval(2)
    while Date() < end {
        if let menu = (axCopy(trash, kAXChildrenAttribute) as? [AXUIElement])?.first(where: {
            (axCopy($0, kAXRoleAttribute) as? String) == kAXMenuRole
        }), let items = axCopy(menu, kAXChildrenAttribute) as? [AXUIElement], !items.isEmpty {
            let hit = items.first {
                emptyTrashTitles.contains(menuTitleKey(axCopy($0, kAXTitleAttribute) as? String ?? ""))
                    && (axCopy($0, kAXEnabledAttribute) as? NSNumber)?.boolValue != false
            }
            if let hit = hit, axPress(hit) { return true }
            AXUIElementPerformAction(menu, kAXCancelAction as CFString)
            return false
        }
        usleep(15_000)
    }
    return false
}

/// macOS startet das Dock danach von selbst wieder.
func restartDock() {
    NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").forEach { _ = kill($0.processIdentifier, SIGTERM) }
}

func dockBool(_ key: String, _ def: Bool) -> Bool { (dockPref(key) as? NSNumber)?.boolValue ?? def }

// Welche App gehört zu einem minimierten Fenster? (Titel → App), kurz zwischengespeichert
var minOwnerCache: (time: CFTimeInterval, map: [String: URL]) = (0, [:])
func minimizedOwners() -> [String: URL] {
    let now = CACurrentMediaTime()
    if now - minOwnerCache.time < 3 { return minOwnerCache.map }
    var map: [String: URL] = [:]
    for a in NSWorkspace.shared.runningApplications where a.activationPolicy == .regular {
        guard let u = a.bundleURL else { continue }
        let ax = AXUIElementCreateApplication(a.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.15)
        guard let wins = axCopy(ax, kAXWindowsAttribute) as? [AXUIElement] else { continue }
        for w in wins where (axCopy(w, kAXMinimizedAttribute) as? NSNumber)?.boolValue == true {
            if let t = axCopy(w, kAXTitleAttribute) as? String { map[t] = u }
        }
    }
    minOwnerCache = (now, map)
    return map
}

// MARK: - Quelle 1: das echte Dock über die Bedienungshilfen

func axSpecs() -> [Spec]? {
    guard AXIsProcessTrusted(),
          let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
    else { return nil }
    let app = AXUIElementCreateApplication(dock.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 0.5)
    guard let kids = axCopy(app, kAXChildrenAttribute) as? [AXUIElement],
          let list = kids.first(where: { (axCopy($0, kAXRoleAttribute) as? String) == kAXListRole }),
          let items = axCopy(list, kAXChildrenAttribute) as? [AXUIElement]
    else { return nil }

    let names = [kAXSubroleAttribute, kAXTitleAttribute, kAXURLAttribute,
                 "AXIsApplicationRunning", "AXStatusLabel"] as CFArray
    var out: [Spec] = []
    var sepN = 0
    for it in items {
        var values: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(it, names, AXCopyMultipleAttributeOptions(), &values) == .success,
              let cf = values else { continue }
        let arr = (cf as NSArray).map { $0 as AnyObject }
        guard arr.count == 5 else { continue }
        func v(_ i: Int) -> AnyObject? {
            let x = arr[i]
            if CFGetTypeID(x) == AXValueGetTypeID(), AXValueGetType(x as! AXValue) == .axError { return nil }
            return x
        }
        let sub = v(0) as? String ?? ""
        let title = v(1) as? String ?? ""
        let url = v(2) as? URL
        let running = (v(3) as? NSNumber)?.boolValue ?? false
        var badge = v(4) as? String
        if badge?.isEmpty == true { badge = nil }

        switch sub {
        case "AXSeparatorDockItem":
            sepN += 1
            out.append(sepSpec(sepN))
        case "AXTrashDockItem":
            var t = trashSpec
            if !title.isEmpty { t.title = title }
            t.ax = it
            out.append(t)
        case "AXApplicationDockItem":
            guard let u = url else { continue }
            let bid = bundleID(for: u)
            out.append(Spec(id: "app:" + (bid ?? u.path), kind: .app, url: u, bundleID: bid,
                            title: title, running: running, badge: badge, ax: it))
        case "AXFolderDockItem":
            guard let u = url else { continue }
            out.append(Spec(id: "dir:" + u.path, kind: .folder, url: u, bundleID: nil,
                            title: title, running: false, badge: nil, ax: it))
        case "AXDocumentDockItem", "AXURLDockItem":
            guard let u = url else { continue }
            out.append(Spec(id: "file:" + u.absoluteString, kind: .file, url: u, bundleID: nil,
                            title: title, running: false, badge: nil, ax: it))
        case "AXMinimizedWindowDockItem":
            out.append(Spec(id: "min:" + title, kind: .minimized, url: url, bundleID: nil,
                            title: title, running: false, badge: nil, ax: it))
        default:
            continue
        }
    }
    if out.contains(where: { $0.kind == .minimized }) {
        let owners = minimizedOwners()
        for i in out.indices where out[i].kind == .minimized { out[i].owner = owners[out[i].title] }
    }
    // doppelte oder randständige Trennstriche entfernen
    var clean: [Spec] = []
    for s in out {
        if s.kind == .separator && (clean.isEmpty || clean.last?.kind == .separator) { continue }
        clean.append(s)
    }
    if clean.last?.kind == .separator { clean.removeLast() }
    return clean.contains(where: { $0.kind == .app }) ? clean : nil
}

/// If the real Dock briefly fails to answer (e.g. under heavy load), keep the last state.
/// Only after several misses in a row use the preferences file, which knows no badges or minimized windows.
struct SourceHold {
    static let limit = 5
    private(set) var misses = 0
    private var hadReal = false
    /// true = keep what is shown, false = apply the new data
    mutating func hold(gotReal: Bool, trusted: Bool) -> Bool {
        if gotReal { misses = 0; hadReal = true; return false }
        misses += 1
        if !trusted || misses >= SourceHold.limit { hadReal = false }
        return hadReal
    }
}

// MARK: - Quelle 2 (Rückfall): die Dock-Einstellungsdatei

func plistApps(_ key: String) -> [Spec] {
    guard let tiles = dockPref(key) as? [[String: Any]] else { return [] }
    var out: [Spec] = []
    for t in tiles {
        guard let data = t["tile-data"] as? [String: Any] else { continue }
        if (t["tile-type"] as? String ?? "").contains("spacer") { continue }
        var url: URL?
        if let fd = data["file-data"] as? [String: Any], let s = fd["_CFURLString"] as? String {
            url = s.hasPrefix("file://") ? URL(string: s) : URL(fileURLWithPath: s)
        }
        let bid = data["bundle-identifier"] as? String
        if url == nil, let bid = bid { url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) }
        guard let u = url else { continue }
        let title = (data["file-label"] as? String) ?? u.deletingPathExtension().lastPathComponent
        let isApp = u.pathExtension == "app"
        let kind: Kind = isApp ? .app : (u.hasDirectoryPath ? .folder : .file)
        let id = isApp ? "app:" + (bid ?? u.path) : (kind == .folder ? "dir:" + u.path : "file:" + u.absoluteString)
        out.append(Spec(id: id, kind: kind, url: u, bundleID: bid, title: title, running: false, badge: nil))
    }
    return out
}

func plistSpecs() -> [Spec] {
    var out: [Spec] = []
    let finder = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")
    out.append(Spec(id: "app:com.apple.finder", kind: .app, url: finder, bundleID: "com.apple.finder",
                    title: "Finder", running: true, badge: nil))
    out += plistApps("persistent-apps")
    let pinned = Set(out.compactMap { $0.bundleID })
    var extra: [Spec] = []
    func addExtra(_ s: Spec) {
        if let b = s.bundleID, pinned.contains(b) { return }
        if extra.contains(where: { $0.id == s.id }) { return }
        extra.append(s)
    }
    if dockBool("show-recents", true) {
        for s in plistApps("recent-apps").prefix(3) { addExtra(s) }
    }
    for a in NSWorkspace.shared.runningApplications where a.activationPolicy == .regular {
        guard let u = a.bundleURL else { continue }
        addExtra(Spec(id: "app:" + (a.bundleIdentifier ?? u.path), kind: .app, url: u, bundleID: a.bundleIdentifier,
                      title: a.localizedName ?? u.deletingPathExtension().lastPathComponent, running: true, badge: nil))
    }
    if !extra.isEmpty { out.append(sepSpec(1)); out += extra }
    out.append(sepSpec(2))
    out += plistApps("persistent-others")
    out.append(trashSpec)
    var runIDs = Set<String>(), runPaths = Set<String>()
    for a in NSWorkspace.shared.runningApplications {
        if let b = a.bundleIdentifier { runIDs.insert(b) }
        if let u = a.bundleURL { runPaths.insert(u.path) }
    }
    for i in out.indices where out[i].kind == .app {
        let s = out[i]
        out[i].running = s.bundleID == "com.apple.finder"
            || (s.bundleID.map { runIDs.contains($0) } ?? false)
            || (s.url.map { runPaths.contains($0.path) } ?? false)
    }
    return out
}

// MARK: - Symbole zeichnen

/// Farbraum für alle Symbole: der des Dock-Bildschirms (sonst sRGB). Mit „Gerätefarben“ wirken Farben blass.
var iconColorSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

/// Zeichnet ein quadratisches Bild mit genau px × px Pixeln.
func drawIcon(px: Int, _ body: (CGFloat) -> Void) -> CGImage? {
    guard px > 0, let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: iconColorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.interpolationQuality = .high
    NSGraphicsContext.saveGraphicsState()
    let g = NSGraphicsContext(cgContext: ctx, flipped: false)
    g.imageInterpolation = .high
    NSGraphicsContext.current = g
    body(CGFloat(px))
    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()
}

func render(_ img: NSImage, px: Int) -> CGImage? {
    drawIcon(px: px) { s in
        img.draw(in: NSRect(x: 0, y: 0, width: s, height: s), from: .zero, operation: .sourceOver, fraction: 1)
    }
}

// Kalender-Symbol mit heutigem Datum (wie im echten Dock)
func calendarIcon(px: Int) -> CGImage? {
    drawIcon(px: px) { s in
        let inset = s * 0.098
        let art = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor(white: 0, alpha: 0.28)
        shadow.shadowBlurRadius = s * 0.025
        shadow.shadowOffset = NSSize(width: 0, height: -s * 0.01)
        shadow.set()
        NSColor.white.setFill()
        NSBezierPath(roundedRect: art, xRadius: art.width * 0.225, yRadius: art.width * 0.225).fill()
        NSShadow().set()
        let now = Date()
        let df = DateFormatter(); df.dateFormat = "EEEEEE"
        let weekday = df.string(from: now).replacingOccurrences(of: ".", with: "")   // „Sa“ wie im Dock
        let day = String(Calendar.current.component(.day, from: now))
        let wdAttr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: art.height * 0.19, weight: .semibold),
                                                     .foregroundColor: NSColor.systemRed]
        let dayAttr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: art.height * 0.56, weight: .regular),
                                                      .foregroundColor: NSColor(white: 0.12, alpha: 1)]
        let wdSize = (weekday as NSString).size(withAttributes: wdAttr)
        (weekday as NSString).draw(at: NSPoint(x: art.midX - wdSize.width / 2, y: art.maxY - art.height * 0.07 - wdSize.height),
                                   withAttributes: wdAttr)
        let daySize = (day as NSString).size(withAttributes: dayAttr)
        (day as NSString).draw(at: NSPoint(x: art.midX - daySize.width / 2, y: art.minY + art.height * 0.05),
                               withAttributes: dayAttr)
    }
}

// Minimiertes Fenster: Fenster-Symbol mit kleinem App-Symbol (ohne Bildschirmaufnahme-Freigabe)
func minimizedIcon(_ appIcon: NSImage?, px: Int, dark: Bool) -> CGImage? {
    drawIcon(px: px) { s in
        let win = NSRect(x: s * 0.08, y: s * 0.2, width: s * 0.84, height: s * 0.62)
        let sh = NSShadow()
        sh.shadowColor = NSColor(white: 0, alpha: 0.35)
        sh.shadowBlurRadius = s * 0.03
        sh.shadowOffset = NSSize(width: 0, height: -s * 0.01)
        sh.set()
        (dark ? NSColor(white: 0.17, alpha: 1) : NSColor(white: 0.97, alpha: 1)).setFill()
        NSBezierPath(roundedRect: win, xRadius: s * 0.05, yRadius: s * 0.05).fill()
        NSShadow().set()
        let bar = NSRect(x: win.minX, y: win.maxY - s * 0.1, width: win.width, height: s * 0.1)
        (dark ? NSColor(white: 0.25, alpha: 1) : NSColor(white: 0.88, alpha: 1)).setFill()
        NSBezierPath(roundedRect: bar, xRadius: s * 0.05, yRadius: s * 0.05).fill()
        let r = s * 0.017
        for (i, c) in [NSColor.systemRed, NSColor.systemYellow, NSColor.systemGreen].enumerated() {
            c.setFill()
            NSBezierPath(ovalIn: NSRect(x: win.minX + s * 0.035 + CGFloat(i) * r * 2.9, y: bar.midY - r,
                                        width: 2 * r, height: 2 * r)).fill()
        }
        appIcon?.draw(in: NSRect(x: s * 0.5, y: s * 0.03, width: s * 0.47, height: s * 0.47),
                      from: .zero, operation: .sourceOver, fraction: 1)
    }
}

// Aktivitätsanzeige als „CPU-Verlauf“ im Dock (wie das echte Dock sie zeigt): schwarzes Feld,
// pro Messung eine Säule, unten rot = System, darüber grün = Benutzer.
func cpuHistoryIcon(_ samples: [CPUSampler.Sample], slots: Int, px: Int, dark: Bool) -> CGImage? {
    drawIcon(px: px) { s in
        let inset = (s * 0.06).rounded()            // Feld ist größer als normale Symbole (wie im echten Dock)
        let box = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        NSColor.black.setFill()
        box.fill()
        // Am echten Dock gemessen (hell 19.12.2026, dunkel 21.12.2026): in beiden Darstellungen gleich.
        let green = NSColor(srgbRed: 53 / 255, green: 199 / 255, blue: 89 / 255, alpha: 1)
        let red = NSColor(srgbRed: 255 / 255, green: 56 / 255, blue: 60 / 255, alpha: 1)
        let w = box.width / CGFloat(slots)
        let first = slots - samples.count
        for (i, v) in samples.enumerated() {
            let x0 = (box.minX + CGFloat(first + i) * w).rounded()
            let x1 = (box.minX + CGFloat(first + i + 1) * w).rounded()
            let hs = (box.height * CGFloat(min(1, v.sys))).rounded()
            let ht = (box.height * CGFloat(min(1, v.user + v.sys))).rounded()
            red.setFill()
            NSRect(x: x0, y: box.minY, width: x1 - x0, height: hs).fill()
            green.setFill()
            NSRect(x: x0, y: box.minY + hs, width: x1 - x0, height: max(0, ht - hs)).fill()
        }
    }
}

/// Misst die CPU-Last wie die Aktivitätsanzeige (Benutzer/System-Anteil seit der letzten Messung).
final class CPUSampler {
    struct Sample { let user: Double; let sys: Double }
    let slots = 26
    private(set) var samples: [Sample] = []
    private(set) var version = 0
    private var prev: [UInt32]?
    private var last: CFTimeInterval = 0
    private let host = mach_host_self()

    func tick(period: Double) {
        let now = CACurrentMediaTime()
        guard prev == nil || now - last >= period - 0.05 else { return }
        last = now
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return }
        let t = [info.cpu_ticks.0, info.cpu_ticks.1, info.cpu_ticks.2, info.cpu_ticks.3]   // user, system, idle, nice
        if let p = prev {
            let d = (0..<4).map { Double(t[$0] &- p[$0]) }
            let total = d.reduce(0, +)
            if total > 0 {
                samples.append(Sample(user: (d[0] + d[3]) / total, sys: d[1] / total))
                if samples.count > slots { samples.removeFirst(samples.count - slots) }
                version += 1
            }
        }
        prev = t
    }
}

// MARK: - Fenster aus dem Dock-Bereich heraushalten, Vollbild erkennen

/// Alle aktiven Bildschirme mit ihrer Lage (oben-links-Koordinaten).
func activeDisplays() -> [(id: UInt32, bounds: CGRect)] {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16), n: UInt32 = 0
    CGGetActiveDisplayList(16, &ids, &n)
    return ids.prefix(Int(n)).map { ($0, CGDisplayBounds($0)) }
}

/// Ein geschützter Bildschirm und die Bildschirme, die unten anschließen: dort bleibt der Weg frei.
struct EdgeZone {
    let area: CGRect
    let below: [CGRect]
}

func edgeZones(_ ids: [UInt32], displays: [(id: UInt32, bounds: CGRect)]) -> [EdgeZone] {
    displays.filter { ids.contains($0.id) }.map { d in
        let b = d.bounds
        return EdgeZone(area: b, below: displays.filter { $0.id != d.id }.map { $0.bounds }
            .filter { abs($0.minY - b.maxY) < 2 && $0.maxX > b.minX && $0.minX < b.maxX })
    }
}

/// Wo der Zeiger stattdessen anhalten soll (nil = er darf dort sein).
func edgeStopPoint(_ p: CGPoint, zones: [EdgeZone]) -> CGPoint? {
    for z in zones {
        let a = z.area
        guard p.x >= a.minX, p.x < a.maxX, p.y > a.maxY - edgeStop, p.y <= a.maxY + 1,
              !z.below.contains(where: { p.x >= $0.minX && p.x < $0.maxX }) else { continue }
        return CGPoint(x: p.x, y: a.maxY - edgeStop)
    }
    return nil
}

/// macOS schiebt das Dock auf den Bildschirm, an dessen unteren Rand man den Zeiger drückt.
/// Dieser Wächter hält den Zeiger auf jedem Bildschirm mit einer Kopie kurz vor dem Rand an, so bleibt das echte Dock,
/// wo es ist. Er läuft in einem eigenen Thread, damit die Maus nie auf die App warten muss.
final class EdgeGuard {
    private let lock = NSLock()
    private var zones: [EdgeZone] = []
    private var tap: CFMachPort?

    /// Leer = nicht schützen
    func protect(_ ids: [CGDirectDisplayID]) {
        let z = ids.isEmpty ? [] : edgeZones(ids, displays: activeDisplays())
        lock.lock(); zones = z; lock.unlock()
        if !z.isEmpty && tap == nil && AXIsProcessTrusted() { start() }
    }

    private func stopPoint(_ p: CGPoint) -> CGPoint? {
        lock.lock(); defer { lock.unlock() }
        return edgeStopPoint(p, zones: zones)
    }

    private func start() {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard let t = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: mask, callback: { _, type, ev, info in
            let g = Unmanaged<EdgeGuard>.fromOpaque(info!).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let t = g.tap { CGEvent.tapEnable(tap: t, enable: true) }
            } else if let q = g.stopPoint(ev.location) {
                ev.location = q
            }
            return Unmanaged.passUnretained(ev)
        }, userInfo: me) else { return }
        tap = t
        let th = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
            CGEvent.tapEnable(tap: t, enable: true)
            CFRunLoopRun()
        }
        th.qualityOfService = .userInteractive
        th.start()
        log("Guarding the bottom edge: the real Dock stays on its display")
    }
}

/// Auf welchem Bildschirm steht das echte Dock gerade?
func realDockDisplay() -> CGDirectDisplayID? {
    guard AXIsProcessTrusted(),
          let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return nil }
    let app = AXUIElementCreateApplication(dock.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 0.5)
    guard let kids = axCopy(app, kAXChildrenAttribute) as? [AXUIElement],
          let list = kids.first(where: { (axCopy($0, kAXRoleAttribute) as? String) == kAXListRole }),
          let p = axPoint(list, kAXPositionAttribute), let z = axSize(list, kAXSizeAttribute), z.width > 0 else { return nil }
    return dockDisplay(CGRect(origin: p, size: z), orientation: dockPref("orientation") as? String ?? "bottom",
                       displays: activeDisplays())
}

/// Weiter weg vom Rand liegt ein Dock nie. Direkt nach dem Umstecken meldet es kurz noch seine alte Stelle.
let dockReach: CGFloat = 40

/// Der Bildschirm, an dessen Rand das Dock liegt. Ausgeblendet liegt es knapp außerhalb, also womöglich schon auf
/// dem Bildschirm daneben oder darunter. Darum zählt der Abstand zum Rand und nicht, wo die Mitte liegt.
func dockDisplay(_ dock: CGRect, orientation: String, displays: [(id: UInt32, bounds: CGRect)]) -> UInt32? {
    func gap(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { max(0, lo - v, v - hi) }
    let near = displays.compactMap { d -> (id: UInt32, gap: CGFloat)? in
        let b = d.bounds
        if orientation == "left" || orientation == "right" {
            guard dock.midY >= b.minY, dock.midY < b.maxY else { return nil }
            return (d.id, gap(orientation == "left" ? b.minX : b.maxX, dock.minX, dock.maxX))
        }
        guard dock.midX >= b.minX, dock.midX < b.maxX else { return nil }
        return (d.id, gap(b.maxY, dock.minY, dock.maxY))
    }
    return near.filter { $0.gap <= dockReach }.min { $0.gap < $1.gap }?.id
}

/// Antwortet das echte Dock kurz nicht (Last, Neustart), gilt der letzte bekannte Bildschirm weiter.
/// Sonst spränge die Kopie für einen Moment auf das echte Dock.
struct DockDisplayHold {
    private var last: UInt32?
    private var misses = 0
    mutating func update(_ fresh: UInt32?, displays: [UInt32], trusted: Bool) -> UInt32? {
        if let id = fresh { last = id; misses = 0; return id }
        // Bildschirm mit dem Dock abgesteckt: macOS setzt das Dock auf den Bildschirm mit der Menüleiste.
        if let id = last, !displays.contains(id) { last = displays.first }
        misses += 1
        if !trusted || misses >= SourceHold.limit { last = nil }
        return last
    }
}

/// Ein normales Fenster einer anderen App (oben-links-Koordinaten).
struct SeenWindow { let pid: pid_t; let num: Int; let bounds: CGRect }

/// Alle sichtbaren Fenster. Eine Abfrage pro Takt reicht für alle Docks.
func seenWindows() -> [SeenWindow]? {
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                kCGNullWindowID) as? [[String: Any]] else { return nil }
    let me = ProcessInfo.processInfo.processIdentifier
    return list.compactMap { w in
        guard (w[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
              let pid = (w[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, pid != me,
              let num = (w[kCGWindowNumber as String] as? NSNumber)?.intValue,
              let bd = w[kCGWindowBounds as String] as? NSDictionary,
              let b = CGRect(dictionaryRepresentation: bd as CFDictionary) else { return nil }
        if let a = (w[kCGWindowAlpha as String] as? NSNumber)?.doubleValue, a < 0.05 { return nil }
        return SeenWindow(pid: pid, num: num, bounds: b)
    }
}

/// Das Fenster, das der Nutzer gerade zieht oder eben noch gezogen hat: das vorderste unter dem Zeiger.
func draggedWindow(_ windows: [SeenWindow], pointer: CGPoint?, sinceDrag: CFTimeInterval) -> Int? {
    guard sinceDrag < 0.5, let p = pointer else { return nil }
    return windows.first { $0.bounds.insetBy(dx: -4, dy: -4).contains(p) }?.num    // beim Ändern der Größe knapp daneben
}

func coversDisplay(_ window: CGRect, _ display: CGRect) -> Bool { window.insetBy(dx: -1, dy: -1).contains(display) }

/// Füllt das Fenster einen Platz, den macOS beim Zoomen und Kacheln vergibt (ganzer Bildschirm, Hälfte, Viertel, auch
/// mit den kleinen Abständen), und reicht es bis ganz nach unten? Dann hat macOS es dorthin gelegt und nicht der Nutzer.
func tiledToBottom(_ b: CGRect, display: CGRect, top: CGFloat) -> Bool {
    func near(_ x: CGFloat, _ y: CGFloat) -> Bool { abs(x - y) <= 12 }
    guard near(b.maxY, display.maxY) else { return false }
    let atSide = near(b.minX, display.minX) || near(b.maxX, display.maxX)
    return near(b.minY, top) || (atSide && near(b.minY, (top + display.maxY) / 2))
}

/// Welche Art Space liegt gerade auf welchem Bildschirm? Nicht öffentlich dokumentiert, aber seit vielen Versionen gleich.
/// Fehlt die Abfrage einmal, zählt nur noch die Lage der Fenster.
let spacesQuery: () -> [[String: Any]] = {
    typealias Connection = @convention(c) () -> Int32
    typealias Copy = @convention(c) (Int32) -> Unmanaged<CFArray>?
    let lib = dlopen(nil, RTLD_LAZY)
    guard let c = dlsym(lib, "CGSMainConnectionID"), let s = dlsym(lib, "CGSCopyManagedDisplaySpaces") else { return { [] } }
    let connection = unsafeBitCast(c, to: Connection.self), copy = unsafeBitCast(s, to: Copy.self)
    return { copy(connection())?.takeRetainedValue() as? [[String: Any]] ?? [] }
}()

/// Bildschirme (UUID), auf denen gerade ein Vollbild-Space liegt (Art 4), auch mit zwei Apps nebeneinander.
func fullscreenUUIDs(_ spaces: [[String: Any]]) -> Set<String> {
    Set(spaces.compactMap { d in
        (d["Current Space"] as? [String: Any])?["type"] as? Int == 4 ? d["Display Identifier"] as? String : nil
    })
}

/// Auf welchen Bildschirmen läuft gerade etwas im Vollbild? Die Fensterlage allein reicht nicht: Unter einer
/// Kameraaussparung liegt ein Vollbildfenster genauso wie ein gezoomtes. Spiele und Videos dagegen decken oft den
/// ganzen Bildschirm ab, ohne einen eigenen Space zu haben.
func fullscreenDisplays(_ windows: [SeenWindow], _ displays: [(id: UInt32, bounds: CGRect)], spaces: Set<String>) -> Set<UInt32> {
    Set(displays.filter { d in
        uuid(d.id).map(spaces.contains) == true || windows.contains {
            // Beim Wechsel zwischen Hell und Dunkel legt ein Systemhelfer (AquaAppearanceHelper) kurz ein Fenster
            // über den ganzen Bildschirm. Vollbild können nur richtige Apps.
            coversDisplay($0.bounds, d.bounds)
                && NSRunningApplication(processIdentifier: $0.pid)?.activationPolicy ?? .regular == .regular
        }
    }.map { $0.id })
}

/// Stable name for a display, survives reconnects (UUID of the display).
func uuid(_ id: CGDirectDisplayID) -> String? {
    guard let u = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
    return CFUUIDCreateString(nil, u) as String?
}

/// Wohin der Nutzer Fenster selbst gelegt hat: Dort bleiben sie, auch über dem Dock (wie beim echten Dock).
/// Die Ausnahme gilt nur an dieser Stelle. Verschiebt macOS das Fenster, etwa beim Umstecken, wandert sie nicht mit.
/// Wer ein Fenster ausblendet oder den Space wechselt, findet es danach so vor, wie er es gelassen hat.
struct PlacedWindows {
    private var last: [Int: CGRect] = [:]        // alle sichtbaren Fenster beim letzten Durchgang, auf allen Bildschirmen
    private var placed: [Int: CGRect] = [:]

    mutating func screensChanged() { last.removeAll() }

    /// others: Fenster, die gerade nicht der Nutzer bewegt, sondern DockTwin oder macOS beim Umstecken.
    mutating func note(_ now: [Int: CGRect], mouseDown: Bool, dragged: Int?, others: Set<Int>) {
        for (num, b) in now where !others.contains(num) {
            guard let old = last[num], old != b else { continue }
            let sameSize = abs(old.width - b.width) < 1 && abs(old.height - b.height) < 1
            // Beim Space-Wechsel rutschen alle Fenster seitlich weg, und macOS meldet jeden Zwischenstand.
            if sameSize && abs(old.minY - b.minY) < 1 && num != dragged { continue }
            // Nur verschoben (Maus oder Touch) oder mit gedrückter Taste in der Größe geändert: Das war der
            // Nutzer. Größe ohne Maus geändert (Zoomen, Kacheln): Dort gilt die Ausnahme nicht.
            if sameSize || mouseDown { placed[num] = b }
        }
        if placed.count > 200 { placed = placed.filter { now[$0.key] != nil } }    // längst geschlossene vergessen
        last = now
    }

    func contains(_ num: Int) -> Bool {
        guard let p = placed[num], let b = last[num] else { return false }
        return p.insetBy(dx: -1, dy: -1).contains(b) && b.insetBy(dx: -1, dy: -1).contains(p)
    }
}

final class WindowKeeper {
    var seenCount: [Int: Int] = [:]
    var gaveUp: [Int: CGRect] = [:]
    var retry: [Int: (bounds: CGRect, tries: Int, at: CFTimeInterval)] = [:]   // keine Antwort: später noch einmal
    var placed = PlacedWindows()
    var movedByUs: [Int: Int] = [:]      // gerade von uns verschoben: diese Änderung ist nicht vom Nutzer
    var settleUntil: CFTimeInterval = 0  // so lange nach einem Bildschirmwechsel verschiebt macOS selbst Fenster

    /// Bildschirm an-/abgesteckt oder umgestellt: macOS räumt Fenster um, das war nicht der Nutzer.
    func screensChanged() {
        placed.screensChanged(); seenCount.removeAll(); gaveUp.removeAll(); retry.removeAll(); movedByUs.removeAll()
        settleUntil = CACurrentMediaTime() + 2
    }

    /// Hält die Fenster auf dem Dock-Bildschirm vom Dock frei.
    func tick(_ windows: [SeenWindow], displayID: CGDirectDisplayID, screen: NSScreen, reserved: CGFloat, dragged: Int?, fix doFix: Bool) {
        let db = CGDisplayBounds(displayID)                       // oben-links-Koordinaten
        let buttonsUp = NSEvent.pressedMouseButtons == 0
        var others = Set(movedByUs.keys)
        if CACurrentMediaTime() < settleUntil { others.formUnion(windows.map { $0.num }.filter { $0 != dragged }) }
        placed.note(Dictionary(windows.map { ($0.num, $0.bounds) }) { $1 }, mouseDown: !buttonsUp,
                    dragged: dragged, others: others)
        movedByUs = movedByUs.compactMapValues { $0 > 1 ? $0 - 1 : nil }
        guard doFix, AXIsProcessTrusted() else { seenCount.removeAll(); return }

        let menuH = max(0, screen.frame.maxY - screen.visibleFrame.maxY)
        let topY = db.minY + menuH
        let limit = db.maxY - reserved
        var seen = Set<Int>()
        for w in windows {
            let b = w.bounds
            guard db.contains(CGPoint(x: b.midX, y: b.midY)), !coversDisplay(b, db), b.width >= 80, b.height >= 50,
                  b.maxY > limit + 1,
                  !placed.contains(w.num) || tiledToBottom(b, display: db, top: topY) else { continue }
            seen.insert(w.num)
            if let g = gaveUp[w.num], g == b { continue }
            let before = retry[w.num].flatMap { $0.bounds == b ? $0 : nil }
            if let r = before, CACurrentMediaTime() < r.at { continue }
            let n = (seenCount[w.num] ?? 0) + 1
            seenCount[w.num] = n
            guard buttonsUp, n >= 2 else { continue }               // nicht während des Ziehens
            let ok = fix(pid: w.pid, bounds: b, topY: topY, limit: limit, displayBottom: db.maxY)
            if ok {
                movedByUs[w.num] = 4                             // ca. 1 s: unsere eigene Verschiebung abwarten
                retry[w.num] = nil
                if n >= 6 { gaveUp[w.num] = b }
            } else {
                // Die App war vielleicht nur beschäftigt: nach 1, 2, 4, 8 und 16 Sekunden noch einmal versuchen.
                let tries = (before?.tries ?? 0) + 1
                retry[w.num] = (b, tries, CACurrentMediaTime() + pow(2, Double(tries - 1)))
                if tries >= 6 { gaveUp[w.num] = b }
            }
        }
        seenCount = seenCount.filter { seen.contains($0.key) }
        gaveUp = gaveUp.filter { seen.contains($0.key) }
        retry = retry.filter { seen.contains($0.key) }
    }

    func fix(pid: pid_t, bounds b: CGRect, topY: CGFloat, limit: CGFloat, displayBottom: CGFloat) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        guard let wins = axCopy(app, kAXWindowsAttribute) as? [AXUIElement] else { return false }
        for win in wins {
            guard let p = axPoint(win, kAXPositionAttribute), let s = axSize(win, kAXSizeAttribute),
                  abs(p.x - b.minX) < 4, abs(p.y - b.minY) < 4,
                  abs(s.width - b.width) < 4, abs(s.height - b.height) < 4 else { continue }
            let sub = axCopy(win, kAXSubroleAttribute) as? String ?? ""
            guard sub == kAXStandardWindowSubrole || sub == kAXDialogSubrole else { return false }
            if (axCopy(win, "AXFullScreen") as? NSNumber)?.boolValue == true { return false }
            let avail = limit - topY
            let top = max(p.y, topY)
            let touchesBottom = abs(b.maxY - displayBottom) < 3        // gezoomt, gekachelt, „füllen“
            if touchesBottom && limit - top >= max(200, s.height * 0.55) {
                // wie beim echten Dock: unten kürzen, oben bleibt
                if p.y < topY { axSetPoint(win, kAXPositionAttribute, CGPoint(x: p.x, y: topY)) }
                axSetSize(win, kAXSizeAttribute, CGSize(width: s.width, height: limit - top))
            } else if s.height <= avail {
                // frei verschobenes Fenster: nach oben schieben, Größe bleibt
                axSetPoint(win, kAXPositionAttribute, CGPoint(x: p.x, y: limit - s.height))
            } else {
                axSetPoint(win, kAXPositionAttribute, CGPoint(x: p.x, y: topY))
                axSetSize(win, kAXSizeAttribute, CGSize(width: s.width, height: avail))
            }
            // Hat die App eine Mindestgröße? Dann wenigstens hochschieben.
            if let p2 = axPoint(win, kAXPositionAttribute), let s2 = axSize(win, kAXSizeAttribute),
               p2.y + s2.height > limit + 1, s2.height <= avail {
                axSetPoint(win, kAXPositionAttribute, CGPoint(x: p2.x, y: limit - s2.height))
            }
            let name = NSRunningApplication(processIdentifier: pid)?.localizedName ?? "pid \(pid)"
            log("Moved window out of the dock area: \(name)")
            return true
        }
        return false
    }
}

// MARK: - Ansichten

final class DockPanel: NSPanel {
    override var canBecomeKey: Bool { false }      // nimmt nie den Tastaturfokus
    override var canBecomeMain: Bool { false }
    // Liquid Glass wird in inaktiven Fenstern fast undurchsichtig gezeichnet. Das echte Dock ist
    // immer „aktiv“ – dasselbe hier, nur für das Aussehen (kein Tastaturfokus).
    @objc func _hasActiveAppearance() -> Bool { true }
    @objc func _hasActiveAppearanceIgnoringKeyFocus() -> Bool { true }
    @objc func _hasKeyAppearance() -> Bool { true }
    @objc func hasKeyAppearance() -> Bool { true }
}

/// Liquid Glass on macOS 26 and later, a frosted blur before that.
func makeGlass() -> NSView {
    if #available(macOS 26.0, *) { return NSGlassEffectView() }
    let v = NSVisualEffectView()
    v.material = .hudWindow
    v.blendingMode = .behindWindow
    v.state = .active
    v.wantsLayer = true
    v.layer?.masksToBounds = true
    v.layer?.cornerCurve = .continuous
    return v
}

func setGlassCorner(_ v: NSView, _ r: CGFloat) {
    if #available(macOS 26.0, *), let g = v as? NSGlassEffectView { g.cornerRadius = r; return }
    v.layer?.cornerRadius = r
}

final class OverlayView: NSView {
    override var isFlipped: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class RootView: NSView {
    weak var ctl: DockController?
    override var isFlipped: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    override func mouseEntered(with event: NSEvent) { ctl?.kick() }
    override func mouseDown(with event: NSEvent) { ctl?.mouseDown(event) }
    override func mouseDragged(with event: NSEvent) { ctl?.mouseDragged(event) }
    override func mouseUp(with event: NSEvent) { ctl?.mouseUp(event) }
    override func rightMouseDown(with event: NSEvent) { ctl?.rightMouseDown(event) }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { ctl?.dragUpdate(sender) ?? [] }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { ctl?.dragUpdate(sender) ?? [] }
    override func draggingExited(_ sender: NSDraggingInfo?) { ctl?.dragEnd() }
    override func draggingEnded(_ sender: NSDraggingInfo) { ctl?.dragEnd() }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool { ctl?.drop(sender) ?? false }
}

/// Das Symbol, das beim Herausziehen am Zeiger hängt, mit Schild „Entfernen“.
final class PullGhost: NSPanel {
    private let icon = CALayer(), tag = CALayer(), text = CATextLayer()
    private let side: CGFloat

    init(image: CGImage?, side: CGFloat, level: NSWindow.Level, scale: CGFloat) {
        self.side = side
        super.init(contentRect: NSRect(x: 0, y: 0, width: max(side, 140), height: side + 34),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        let v = NSView(frame: NSRect(origin: .zero, size: frame.size))
        v.wantsLayer = true
        contentView = v
        icon.contents = image
        icon.contentsGravity = .resizeAspect
        icon.frame = CGRect(x: (frame.width - side) / 2, y: 0, width: side, height: side)
        let title = L("Remove", "Entfernen")
        let font = NSFont.systemFont(ofSize: 13, weight: .medium)
        let tw = ceil((title as NSString).size(withAttributes: [.font: font]).width) + 22
        let lh = ceil(font.ascender - font.descender)
        tag.frame = CGRect(x: (frame.width - tw) / 2, y: side + 6, width: tw, height: 26)
        tag.backgroundColor = NSColor(white: 0.12, alpha: 0.88).cgColor
        tag.cornerRadius = 8
        tag.isHidden = true
        text.string = title
        text.font = font
        text.fontSize = 13
        text.alignmentMode = .center
        text.foregroundColor = NSColor.white.cgColor
        text.contentsScale = max(2, scale)
        text.frame = CGRect(x: 0, y: (26 - lh) / 2, width: tw, height: lh)
        tag.addSublayer(text)
        v.layer?.addSublayer(icon)
        v.layer?.addSublayer(tag)
    }

    func move(to pt: NSPoint, removing: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tag.isHidden = !removing
        CATransaction.commit()
        setFrameOrigin(NSPoint(x: pt.x - frame.width / 2, y: pt.y - side / 2))
        if !isVisible { orderFrontRegardless() }
    }
}

final class MenuAction: NSObject {
    let f: () -> Void
    init(_ f: @escaping () -> Void) { self.f = f }
    @objc func run() { f() }
}

// MARK: - Steuerung

/// Ein- und Ausblenden eines kompakten Docks, wie beim echten Dock: Zeiger kurz am Rand zeigt es, kurz nach dem
/// Verlassen verschwindet es. Beginnt das Ausblenden, während der Zeiger woanders ist, ist es sofort weg.
struct EdgeReveal {
    private var shown = true
    private var hiding = false
    private var since: CFTimeInterval?       // seit wann ein Wechsel ansteht

    mutating func update(autohide: Bool, inside: Bool, atEdge: Bool, now: CFTimeInterval) -> Bool {
        let begins = autohide && !hiding
        hiding = autohide
        let want = !autohide || atEdge || shown && inside
        guard want != shown else { since = nil; return shown }
        let start = since ?? now
        since = start
        if now - start >= (begins || !autohide ? 0 : want ? revealDelay : hideDelay) { shown = want; since = nil }
        return shown
    }
}

/// Steht der Zeiger an dem Bildschirmrand, an dem das Dock liegt? side 0 = unten, 1 = links, 2 = rechts.
/// Grenzt dort ein anderer Bildschirm an, hält der Zeiger nicht am Rand an. Dann reicht es, knapp davor zu sein.
func atPanelEdge(_ m: CGPoint, of f: CGRect, side: Int, screens: [CGRect]) -> Bool {
    guard f.contains(m) else { return false }
    let gap: CGFloat, beyond: CGPoint
    switch side {
    case 1: gap = m.x - f.minX; beyond = CGPoint(x: f.minX - 2, y: m.y)
    case 2: gap = f.maxX - m.x; beyond = CGPoint(x: f.maxX + 2, y: m.y)
    default: gap = m.y - f.minY; beyond = CGPoint(x: m.x, y: f.minY - 2)
    }
    return gap <= (screens.contains { $0.contains(beyond) } ? 8 : edgeReach)
}

let menuGap: CGFloat = 12        // Abstand zwischen Symbol und Menü in einem kompakten Dock
let menuInset: CGFloat = 5       // macOS setzt den ersten Eintrag an die genannte Stelle, das Menü beginnt so weit darüber

/// Wo das Menü neben einem Symbol aufgeht: darüber, rechts oder links davon, je nach Rand.
func menuCorner(side: Int, icon: CGRect, menu: CGSize) -> CGPoint {
    let middle = icon.midY + menu.height / 2 - menuInset
    switch side {
    case 1: return CGPoint(x: icon.maxX + menuGap, y: middle)
    case 2: return CGPoint(x: icon.minX - menuGap - menu.width, y: middle)
    default: return CGPoint(x: icon.midX, y: icon.maxY + menuGap + menu.height - menuInset)
    }
}

/// `NSMenu.size` zählt auch Einträge mit, die erst mit gedrückter Wahltaste erscheinen („Sofort beenden“).
func visibleSize(_ menu: NSMenu) -> NSSize {
    let shown = NSMenu()
    for item in menu.items where !item.isAlternate { shown.addItem(item.copy() as! NSMenuItem) }
    return shown.size
}

/// Dateien lassen sich auf Apps und in den Papierkorb legen.
func dropOperation(_ kind: Kind) -> NSDragOperation {
    switch kind {
    case .app: return .generic
    case .trash: return .move
    default: return []
    }
}

func droppedFiles(_ s: NSDraggingInfo) -> [URL] {
    s.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
}

/// Einfaches Dock für weitere Bildschirme und für den linken oder rechten Rand. Es benutzt die Symbole und Aktionen
/// der großen Kopie. Verborgen lässt es Klicks durch, neu angelegt ist es verborgen.
final class CompactPanel: NSPanel {
    var signature = ""               // was gerade gezeichnet ist
    var side = 0
    var reveal = EdgeReveal()
    var busy = false                 // Symbol gedrückt oder Menü offen: nicht neu aufbauen, nicht ausblenden

    convenience init(level: NSWindow.Level) {
        self.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        allowsToolTipsWhenApplicationIsInactive = true       // DockTwin ist nie die aktive App
        animationBehavior = .none                            // sonst bleibt ein entferntes Dock bei gesperrtem Bildschirm liegen
        alphaValue = 0
        ignoresMouseEvents = true
    }

    /// Blendet weich über. Hinausschieben ginge nicht: Neben dem Rand kann der nächste Bildschirm liegen.
    func present(_ on: Bool) {
        guard on == ignoresMouseEvents else { return }
        ignoresMouseEvents = !on
        if on { orderFrontRegardless() }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.15; animator().alphaValue = on ? 1 : 0 }) { [weak self] in
            if self?.ignoresMouseEvents == true { self?.orderOut(nil) }
        }
    }
}

/// Ein Symbol in einem kompakten Dock. Drücken, Halten und Ablegen wie im echten Dock.
final class MirrorButton: NSButton {
    var entry: Entry?
    var onOpen: (NSEvent.ModifierFlags) -> Void = { _ in }
    var onMenu: () -> Void = {}
    var onDrop: ([URL]) -> Bool = { _ in false }
    var stillDown: () -> Bool = { NSEvent.pressedMouseButtons & 1 != 0 }

    private func whileBusy(_ body: () -> Void) {
        let panel = window as? CompactPanel
        panel?.busy = true
        body()
        panel?.busy = false
    }

    private func nextMouse(until end: Date) -> NSEvent? {
        NSApp.nextEvent(matching: [.leftMouseUp, .leftMouseDragged], until: end, inMode: .eventTracking, dequeue: true)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func rightMouseDown(with event: NSEvent) { whileBusy(onMenu) }

    /// Loslassen auf dem Symbol öffnet, daneben nicht. Gedrückt halten zeigt das Menü, Ctrl-Klick auch.
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        let held = Date(timeIntervalSinceNow: holdDelay)
        whileBusy {
            defer { highlight(false) }
            var inside = true
            while true {
                highlight(inside)
                var next = nextMouse(until: inside ? held : Date(timeIntervalSinceNow: 1))
                if next == nil && !stillDown() {              // schon losgelassen, das Ereignis ist noch unterwegs
                    next = nextMouse(until: Date(timeIntervalSinceNow: 0.2))
                    if next == nil { return }                 // oder verloren, etwa beim Abstecken
                }
                guard let ev = next else {
                    if inside { onMenu(); return }
                    continue
                }
                inside = bounds.contains(convert(ev.locationInWindow, from: nil))
                if ev.type == .leftMouseUp {
                    if inside { onOpen(ev.modifierFlags) }
                    return
                }
            }
        }
    }

    // VoiceOver soll den Knopf selbst sehen. Sonst zeigt NSButton nur seine Zelle, ohne Namen und ohne Menü.
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityPerformPress() -> Bool { onOpen([]); return true }
    override func accessibilityPerformShowMenu() -> Bool { whileBusy(onMenu); return true }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let op = draggingUpdated(sender)
        highlight(op != [])
        return op
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { entry.map { dropOperation($0.kind) } ?? [] }
    override func draggingExited(_ sender: NSDraggingInfo?) { highlight(false) }
    override func draggingEnded(_ sender: NSDraggingInfo) { highlight(false) }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool { onDrop(droppedFiles(sender)) }
}

/// Rotes Kennzeichen. Klicks gehen durch auf das Symbol darunter.
final class MirrorBadge: NSTextField {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Punkt für eine laufende App.
final class MirrorDot: NSView {}

let compactSizes = [32, 48, 64, 80]
let compactGap: CGFloat = 4      // Abstand zwischen den Symbolen eines kompakten Panels

/// Lage eines kompakten Panels: side 0 = unten, 1 = links, 2 = rechts. Bei Platzmangel werden die Symbole kleiner.
func compactLayout(in f: CGRect, side: Int, tile: CGFloat, count: Int) -> (frame: CGRect, slot: CGFloat)? {
    guard count > 0 else { return nil }
    let length = side == 0 ? f.width : f.height
    let slot = min(tile + compactGap, floor((length - 20) / CGFloat(count)))
    guard slot > compactGap else { return nil }
    let total = slot * CGFloat(count) + 12, depth = slot + 12
    switch side {
    case 1: return (CGRect(x: f.minX + 4, y: (f.midY - total / 2).rounded(), width: depth, height: total), slot)
    case 2: return (CGRect(x: f.maxX - depth - 4, y: (f.midY - total / 2).rounded(), width: depth, height: total), slot)
    default: return (CGRect(x: (f.midX - total / 2).rounded(), y: f.minY + 4, width: total, height: depth), slot)
    }
}

/// Which displays get a copy. ids[0] is the menu bar display. The real Dock's display never gets one.
func mirrorTargets(_ ids: [UInt32], real: UInt32?, selected: UInt32?, all: Bool) -> [UInt32] {
    guard ids.count > 1 else { return [] }
    let known = real.flatMap { ids.contains($0) ? $0 : nil }
    // Unknown Dock position: trust an explicit choice, even if it is the menu bar display.
    if !all, known == nil, let id = selected, ids.contains(id) { return [id] }
    let available = ids.filter { $0 != known ?? ids[0] }
    if all { return available }
    // Automatic = first display without the menu bar; the menu bar display only if nothing else is free.
    let pick = available.first { $0 == selected } ?? available.first { $0 != ids[0] } ?? ids[0]
    return [pick]
}

final class DockController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var panel: DockPanel!
    var compactPanels: [UInt32: CompactPanel] = [:]
    var compactScreens: [(NSScreen, UInt32)] = []
    var paused = false
    var hotKey: EventHotKeyRef?
    var previousCount = 0
    var compactPx = 0                     // so viele Pixel brauchen die Symbole der kompakten Panels
    var fullDisplays = Set<UInt32>()      // hier läuft gerade etwas im Vollbild
    var dockHold = DockDisplayHold()
    var screensDirty = false              // Bildschirme geändert: Lage neu setzen, auch wenn der Bildschirm derselbe ist

    func toggleVisibility() {
        paused.toggle()
        refreshSource()
    }

    func displayMenu(_ menu: NSMenu) {
        let d = UserDefaults.standard
        for s in NSScreen.screens {
            guard let id = displayID(of: s), let key = uuid(id) else { continue }
            let item = NSMenuItem(title: s.localizedName + " (\(id))", action: nil, keyEquivalent: "")
            let sub = NSMenu()
            item.submenu = sub
            menu.addItem(item)
            func option(_ title: String, _ pref: String, _ value: Int) {
                let name = pref + key
                let a = MenuAction { [weak self] in d.set(value, forKey: name); self?.refreshSource() }
                statusActions.append(a)
                let i = NSMenuItem(title: title, action: #selector(MenuAction.run), keyEquivalent: "")
                i.target = a
                i.state = d.integer(forKey: name) == value ? .on : .off
                sub.addItem(i)
            }
            option(L("Bottom", "Unten"), "edge.", 0)
            option(L("Left", "Links"), "edge.", 1)
            option(L("Right", "Rechts"), "edge.", 2)
            sub.addItem(.separator())
            option(L("Match Dock size", "Größe wie im Dock"), "size.", 0)
            for size in compactSizes { option("\(size) pt", "size.", size) }
        }
    }

    /// Gewählte Symbolgröße für einen Bildschirm, sonst die des echten Docks.
    func tileSize(for id: CGDirectDisplayID) -> CGFloat {
        let own = id == 0 ? 0 : UserDefaults.standard.integer(forKey: "size." + (uuid(id) ?? ""))
        return compactSizes.contains(own) ? CGFloat(own) : CGFloat((dockPref("tilesize") as? NSNumber)?.doubleValue ?? Double(defaultTile))
    }

    func compactRefresh() {
        let d = UserDefaults.standard
        let live = entries.filter { $0.target > 0 && $0.kind != .separator }
        if compactScreens.contains(where: { compactPanels[$0.1] == nil }) { envTick() }    // Vollbild kennen, bevor ein neues erscheint
        var current = Set<UInt32>()
        for (s, id) in compactScreens {
            let side = d.integer(forKey: "edge." + (uuid(id) ?? ""))
            guard let (frame, slot) = compactLayout(in: s.visibleFrame, side: side, tile: tileSize(for: id), count: live.count) else { continue }
            current.insert(id)
            let win = compactPanels[id] ?? CompactPanel(level: panel.level)
            compactPanels[id] = win
            // Gedrückt, Menü offen oder eine Datei darüber: später neu aufbauen, sonst ginge der Klick verloren.
            if win.busy || NSEvent.pressedMouseButtons != 0 && win.frame.contains(NSEvent.mouseLocation) { continue }
            let signature = "\(frame)-\(side)-\(indicatorsPref)" + live.map {
                "\($0.id)\($0.title)\($0.renderedKey)\($0.badge ?? "")\($0.running)\(dimmed($0))"
            }.joined(separator: "|")
            if win.signature == signature {
                if win.frame != frame { win.setFrame(frame, display: true) }   // beim Umstecken von macOS verschoben
                continue
            }
            win.signature = signature
            win.side = side
            win.setFrame(frame, display: false)
            let bg = NSVisualEffectView(frame: NSRect(origin: .zero, size: frame.size))
            bg.state = .active
            bg.material = .hudWindow
            bg.wantsLayer = true
            bg.layer?.cornerRadius = min(18, slot/3)
            bg.layer?.masksToBounds = true
            win.contentView = bg
            for (i,e) in live.enumerated() {
                let pos = CGFloat(i) * slot + 6
                let button = MirrorButton(frame: NSRect(x: side == 0 ? pos : 6, y: side == 0 ? 6 : frame.height - pos - slot, width: slot, height: slot))
                button.entry = e
                button.onOpen = { [weak self] in self?.activate(e, mods: $0) }
                button.onMenu = { [weak self, weak button] in if let b = button { self?.showMenu(e, beside: b, side: side) } }
                button.onDrop = { [weak self] in self?.receive($0, on: e) ?? false }
                button.registerForDraggedTypes([.fileURL])
                button.cell?.setAccessibilityElement(false)
                button.isBordered = false
                button.appearance = NSAppearance(named: .aqua)   // gedrückt immer dunkler, sonst würde es im Dunkelmodus heller
                button.title = ""
                button.toolTip = e.title
                button.setAccessibilityLabel(e.badge.map { "\(e.title), \($0)" } ?? e.title)
                button.imagePosition = .imageOnly
                button.imageScaling = .scaleProportionallyDown
                button.alphaValue = dimmed(e) ? 0.5 : 1
                if let image = e.bigImage ?? e.restImage {
                    button.image = NSImage(cgImage: image, size: NSSize(width: slot - compactGap, height: slot - compactGap))
                }
                bg.addSubview(button)
                if indicatorsPref && e.running {
                    let f = button.frame, size: CGFloat = 4      // füllt den Rand zwischen Symbol und Panel, mit etwas Luft
                    let dot = MirrorDot(frame: NSRect(x: side == 0 ? f.midX - size / 2 : side == 1 ? f.minX - size : f.maxX,
                                                      y: side == 0 ? f.minY - size : f.midY - size / 2, width: size, height: size))
                    dot.wantsLayer = true
                    dot.layer?.backgroundColor = e.dot.backgroundColor
                    dot.layer?.cornerRadius = size / 2
                    bg.addSubview(dot)
                }
                if let text = e.badge, !text.isEmpty {
                    let badge = MirrorBadge(labelWithString: text)
                    badge.font = .boldSystemFont(ofSize: max(9, slot * 0.21))
                    badge.textColor = .white
                    badge.alignment = .center
                    badge.sizeToFit()
                    let h = badge.frame.height
                    badge.setFrameSize(NSSize(width: min(slot, max(h, badge.frame.width + h * 0.3)), height: h))
                    badge.wantsLayer = true
                    badge.layer?.backgroundColor = NSColor.systemRed.cgColor
                    badge.layer?.cornerRadius = h / 2
                    badge.cell?.setAccessibilityElement(false)   // steht schon im Namen des Knopfs
                    badge.setFrameOrigin(NSPoint(x: button.frame.maxX - badge.frame.width, y: button.frame.maxY - h))
                    bg.addSubview(badge)
                }
            }
        }
        for id in Array(compactPanels.keys) where !current.contains(id) { compactPanels.removeValue(forKey: id)?.orderOut(nil) }
    }

    /// „Versteckte Apps abgeblendet zeigen“ aus den Dock-Einstellungen.
    func dimmed(_ e: Entry) -> Bool { showHiddenPref && e.hiddenApp }

    /// Zeigt und verbirgt die kompakten Docks (alle 0,1 s).
    func compactTick(mouse m: NSPoint = NSEvent.mouseLocation, now: CFTimeInterval = CACurrentMediaTime()) {
        for (s, id) in compactScreens {
            guard let win = compactPanels[id] else { continue }
            let hides = autohidePref || fullDisplays.contains(id)
            win.present(win.reveal.update(
                autohide: hides, inside: win.busy || win.frame.insetBy(dx: -4, dy: -4).contains(m),
                atEdge: hides && atPanelEdge(m, of: s.frame, side: win.side, screens: NSScreen.screens.map { $0.frame }), now: now))
        }
    }

    let root = RootView()
    let glass = makeGlass()
    let overlay = OverlayView()
    var link: CADisplayLink?
    var entries: [Entry] = []
    var firstLoad = true
    var screen: NSScreen?
    var displayID: CGDirectDisplayID = 0
    // Einstellungen des echten Docks
    var baseTile: CGFloat = 48
    var largeSize: CGFloat = 78
    var magnifyOn = true
    var autohidePref = false
    var showHiddenPref = false
    var indicatorsPref = true
    var launchAnimPref = true
    var glassKey = ""
    // Zustand
    var p: CGFloat = 0                    // Vergrößerung 0…1
    var hovering = false
    var hoverX: CGFloat = 0
    var reveal: CGFloat = 1               // 1 = sichtbar, 0 = ausgeblendet (Vollbild/automatisch)
    var revealTarget: CGFloat = 1
    var edgeSince: CFTimeInterval?
    var leaveSince: CFTimeInterval?
    var fullscreenOnScreen = false
    var lastStep: CFTimeInterval = 0
    var slabRect = NSRect.zero            // Glas in Bildschirmkoordinaten
    var restSlabH: CGFloat = 62
    var iconBaseY: CGFloat = 0
    var maxSizeNow: CGFloat = 48
    var pressedID: String?
    var dragPoint: NSPoint?
    var menuOpen = false
    var menuActions: [MenuAction] = []
    var holdTimer: Timer?
    var heldOpened = false
    var pressPoint = NSPoint.zero
    var pullID: String?                   // Symbol, das gerade aus dem Dock gezogen wird
    var pullGhost: PullGhost?
    var isDark = true
    var colorsReady = false
    var trashFull = false
    var calendarDay = 0
    var renderBase: CGFloat = 48          // Ruhegröße, für die die Symbole gezeichnet sind
    var colorSpaceTag = ""
    var iconTheme = ""                    // Symbol-Stil aus „Darstellung“ (leer = Standard)
    var appearanceObs: NSKeyValueObservation?
    let cpu = CPUSampler()
    var activityIconType = 0              // Einstellung der Aktivitätsanzeige: 6 = CPU-Verlauf im Dock
    var defaultAdaptive: Int? = nil       // per Messung abgestimmt (siehe applyGlassSettings)
    let labelBG = CALayer()
    let labelText = CATextLayer()
    var labelFor: String?
    let keeper = WindowKeeper()
    let edge = EdgeGuard()
    var refreshPending = false
    var lastMode = ""
    var sourceHold = SourceHold()
    var timers: [Timer] = []
    var statusItem: NSStatusItem?
    var statusActions: [MenuAction] = []

    var autohide: Bool { fullscreenOnScreen || autohidePref }
    var fullyHidden: Bool { reveal == 0 && revealTarget == 0 }

    func applicationDidFinishLaunching(_ n: Notification) {
        panel = DockPanel(contentRect: NSRect(x: 0, y: 0, width: 200, height: 60),
                          styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.animationBehavior = .none
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)))
        // auch in Vollbild-Spaces verfügbar – dort blendet DockTwin sich selbst aus und am Rand ein
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        root.ctl = self
        root.wantsLayer = true
        panel.contentView = root
        root.addSubview(glass)
        overlay.wantsLayer = true
        overlay.frame = root.bounds
        overlay.autoresizingMask = [.width, .height]
        overlay.layer?.masksToBounds = false
        root.addSubview(overlay)
        root.registerForDraggedTypes([.fileURL])
        applyGlassSettings()

        labelBG.zPosition = 20
        labelBG.cornerRadius = 8
        labelBG.borderWidth = 0.5
        labelBG.shadowOpacity = 0.25
        labelBG.shadowRadius = 6
        labelBG.shadowOffset = CGSize(width: 0, height: -2)
        labelBG.isHidden = true
        labelText.alignmentMode = .center
        labelText.contentsScale = 2
        labelBG.addSublayer(labelText)
        overlay.layer?.addSublayer(labelBG)

        link = root.displayLink(target: self, selector: #selector(step(_:)))
        link?.add(to: .main, forMode: .common)
        link?.isPaused = true

        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didActivateApplicationNotification, NSWorkspace.didHideApplicationNotification,
                     NSWorkspace.didUnhideApplicationNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.activeSpaceDidChangeNotification] {
            ws.addObserver(self, selector: #selector(scheduleRefresh), name: name, object: nil)
        }
        ws.addObserver(self, selector: #selector(envTick), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        // Hell/Dunkel (auch „Automatisch“) und Symbol-Stil: sofort übernehmen
        for name in ["AppleInterfaceThemeChangedNotification", "AppleColorPreferencesChangedNotification",
                     "AppleIconAppearanceThemeChangedNotification"] {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(appearanceChanged),
                                                                name: NSNotification.Name(name), object: nil)
        }
        appearanceObs = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.appearanceChanged() }
        }
        timers.append(Timer.scheduledTimer(timeInterval: 1.0, target: self, selector: #selector(refreshSource),
                                           userInfo: nil, repeats: true))
        timers.append(Timer.scheduledTimer(timeInterval: 0.25, target: self, selector: #selector(envTick),
                                           userInfo: nil, repeats: true))
        timers.append(Timer.scheduledTimer(timeInterval: 0.1, target: self, selector: #selector(idleCheck),
                                           userInfo: nil, repeats: true))

        setupStatusItem()
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            controller.toggleVisibility()
            return noErr
        }, 1, [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))], nil, nil)
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_D), UInt32(controlKey | optionKey | cmdKey),
            EventHotKeyID(signature: 0x4454574E, id: 1), GetApplicationEventTarget(), 0, &hotKey)
        if result != noErr { log("Shortcut unavailable") }
        welcomeIfNeeded()
        refreshSource()
        layoutAndDraw(expanded: false, now: CACurrentMediaTime())
        log("DockTwin \(appVersion) started")
    }

    // MARK: Menu bar icon, first launch, login item

    func setupStatusItem() {
        guard statusItem == nil, !UserDefaults.standard.bool(forKey: "hideMenuBarIcon") else { return }
        let it = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let img = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "DockTwin")
        img?.isTemplate = true
        it.button?.image = img
        it.button?.toolTip = "DockTwin"
        let menu = NSMenu()
        menu.delegate = self
        it.menu = menu
        statusItem = it
    }

    /// Opening DockTwin again (Finder, Spotlight) brings the menu bar icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        UserDefaults.standard.set(false, forKey: "hideMenuBarIcon")
        setupStatusItem()
        return false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === statusItem?.menu else { return }
        menu.removeAllItems()
        statusActions.removeAll()
        let d = UserDefaults.standard
        @discardableResult
        func add(_ title: String, to m: NSMenu = menu, on: Bool? = nil, key: String = "", _ f: (() -> Void)?) -> NSMenuItem {
            let it = NSMenuItem(title: title, action: nil, keyEquivalent: key)
            if let f = f {
                let a = MenuAction(f); statusActions.append(a)
                it.target = a; it.action = #selector(MenuAction.run)
            } else { it.isEnabled = false }
            if let on = on { it.state = on ? .on : .off }
            m.addItem(it)
            return it
        }
        add("DockTwin \(appVersion)", nil)
        if !AXIsProcessTrusted() {
            add(L("⚠︎ Allow Accessibility Access…", "⚠︎ Bedienungshilfen erlauben …")) { [weak self] in self?.openAccessibilitySettings() }
        }
        if NSScreen.screens.count < 2 {
            add(L("Connect a second display to see the dock", "Schließe einen zweiten Bildschirm an"), nil)
        }
        menu.addItem(.separator())

        add((paused ? L("Show Docks", "Docks anzeigen") : L("Hide Docks", "Docks ausblenden")) + (hotKey == nil ? "" : "   ⌃⌥⌘D")) { [weak self] in self?.toggleVisibility() }
        add(L("Show on all extra displays", "Auf allen weiteren Bildschirmen"), on: d.bool(forKey: "allDisplays")) { [weak self] in
            d.set(!d.bool(forKey: "allDisplays"), forKey: "allDisplays"); self?.refreshSource()
        }
        add(L("Show when a display connects", "Beim Anschließen wieder einblenden"), on: d.bool(forKey: "resumeConnected")) {
            d.set(!d.bool(forKey: "resumeConnected"), forKey: "resumeConnected")
        }
        let prefs = NSMenuItem(title: L("Size and position", "Größe und Position"), action: nil, keyEquivalent: "")
        let settings = NSMenu()
        displayMenu(settings)
        prefs.submenu = settings
        menu.addItem(prefs)
        add(L("Setup assistant…", "Einrichtung …")) { [weak self] in
            d.removeObject(forKey: "welcomeShown"); self?.welcomeIfNeeded()
        }
        let sub = NSMenu()
        let wanted = d.string(forKey: "displayUUID")
        add(L("Automatic (first display without menu bar)", "Automatisch (erster Bildschirm ohne Menüleiste)"),
            to: sub, on: wanted == nil) { [weak self] in
            d.removeObject(forKey: "displayUUID"); self?.refreshSource()
        }
        sub.addItem(.separator())
        for s in NSScreen.screens {
            guard let id = displayID(of: s), let u = uuid(id), CGDisplayMirrorsDisplay(id) == kCGNullDirectDisplay else { continue }
            let main = s == NSScreen.screens.first ? L(" (menu bar)", " (Menüleiste)") : ""
            add(s.localizedName + main, to: sub, on: wanted == u) { [weak self] in
                d.set(u, forKey: "displayUUID"); self?.refreshSource()
            }
        }
        let disp = NSMenuItem(title: L("Show Dock On", "Dock anzeigen auf"), action: nil, keyEquivalent: "")
        disp.isEnabled = !d.bool(forKey: "allDisplays")
        disp.submenu = sub
        menu.addItem(disp)

        add(L("Keep Windows Clear of the Dock", "Fenster vom Dock fernhalten"),
            on: d.object(forKey: "keepWindowsClear") as? Bool ?? true) {
            d.set(!(d.object(forKey: "keepWindowsClear") as? Bool ?? true), forKey: "keepWindowsClear")
        }
        add(L("Keep the Real Dock on Its Display", "Echtes Dock auf seinem Bildschirm halten"),
            on: d.object(forKey: "keepDockInPlace") as? Bool ?? true) { [weak self] in
            d.set(!(d.object(forKey: "keepDockInPlace") as? Bool ?? true), forKey: "keepDockInPlace")
            self?.refreshSource()
        }
        add(L("Open at Login", "Beim Anmelden öffnen"), on: SMAppService.mainApp.status == .enabled) { [weak self] in
            self?.setLoginItem(SMAppService.mainApp.status != .enabled)
        }
        add(L("Hide Menu Bar Icon", "Symbol in der Menüleiste ausblenden")) { [weak self] in
            guard let self = self, let it = self.statusItem else { return }
            let a = NSAlert()
            a.messageText = L("Hide the menu bar icon?", "Symbol in der Menüleiste ausblenden?")
            a.informativeText = L("To show it again, open DockTwin again (for example with Spotlight).",
                                  "Um es wieder zu zeigen, öffne DockTwin einfach noch einmal (zum Beispiel mit Spotlight).")
            a.addButton(withTitle: L("Hide", "Ausblenden"))
            a.addButton(withTitle: L("Cancel", "Abbrechen"))
            NSApp.activate()
            guard a.runModal() == .alertFirstButtonReturn else { return }
            d.set(true, forKey: "hideMenuBarIcon")
            NSStatusBar.system.removeStatusItem(it)
            self.statusItem = nil
        }
        menu.addItem(.separator())
        add(L("Check for Updates…", "Nach Updates suchen …")) {
            NSWorkspace.shared.open(repoURL.appendingPathComponent("releases/latest"))
        }
        add(L("DockTwin on GitHub", "DockTwin auf GitHub")) { NSWorkspace.shared.open(repoURL) }
        menu.addItem(.separator())
        add(L("Quit DockTwin", "DockTwin beenden"), key: "q") { NSApp.terminate(nil) }
    }

    func openAccessibilitySettings() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(u)
        }
        log("Asked for Accessibility permission")
    }

    func setLoginItem(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            log(on ? "Open at login: on" : "Open at login: off")
        } catch {
            log("Login item failed: \(error.localizedDescription)")
        }
    }

    /// First launch: explain what DockTwin needs, offer to open at login.
    func welcomeIfNeeded() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: "welcomeShown") else {
            if !AXIsProcessTrusted() { log("Accessibility permission missing: using the Dock preferences file") }
            return
        }
        d.set(true, forKey: "welcomeShown")
        let a = NSAlert()
        a.messageText = L("Welcome to DockTwin", "Willkommen bei DockTwin")
        var text = L("""
            DockTwin shows a copy of your Dock on your second display. It follows your Dock automatically: \
            same apps, same order, same settings.

            For an exact copy (running apps, badges, minimized windows, clicks that behave like the real Dock) \
            DockTwin needs Accessibility access. Nothing leaves your Mac.
            """, """
            DockTwin zeigt eine Kopie deines Docks auf deinem zweiten Bildschirm. Es folgt deinem Dock \
            automatisch: gleiche Apps, gleiche Reihenfolge, gleiche Einstellungen.

            Für eine exakte Kopie (laufende Apps, Kennzeichen, minimierte Fenster, Klicks wie im echten Dock) \
            braucht DockTwin die Freigabe „Bedienungshilfen“. Nichts verlässt deinen Mac.
            """)
        if NSScreen.screens.count < 2 {
            text += L("\n\nNo second display is connected right now. The dock appears as soon as you connect one.",
                      "\n\nGerade ist kein zweiter Bildschirm angeschlossen. Das Dock erscheint, sobald du einen anschließt.")
        }
        let connected = NSScreen.screens.count > 1
        let ready = AXIsProcessTrusted()
        text += "\n\n" + (connected ? "✓ " : "○ ") + L("1. Connect a display", "1. Bildschirm anschließen")
        text += "\n" + (ready ? "✓ " : "○ ") + L("2. Enable Accessibility", "2. Bedienungshilfen aktivieren")
        text += "\n" + L("3. Choose size and position from the menu bar.", "3. Größe und Position in der Menüleiste wählen.")
        a.informativeText = text
        if let icon = NSImage(named: "AppIcon") { a.icon = icon }
        a.addButton(withTitle: ready ? "OK" : L("Allow Access…", "Zugriff erlauben …"))
        a.addButton(withTitle: L("Later", "Später"))
        a.showsSuppressionButton = true
        a.suppressionButton?.title = L("Open DockTwin at login", "DockTwin beim Anmelden öffnen")
        a.suppressionButton?.state = SMAppService.mainApp.status == .enabled ? .on : .off
        NSApp.activate()
        let r = a.runModal()
        if (a.suppressionButton?.state == .on) != (SMAppService.mainApp.status == .enabled) { setLoginItem(a.suppressionButton?.state == .on) }
        if r == .alertFirstButtonReturn && !AXIsProcessTrusted() { openAccessibilitySettings() }
    }

    // MARK: Bildschirm, Einstellungen, Quelle

    func displayID(of s: NSScreen) -> CGDirectDisplayID? {
        (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber).map { CGDirectDisplayID($0.uint32Value) }
    }

    func updateScreen() {
        let d = UserDefaults.standard
        let screens = NSScreen.screens.compactMap { s -> (NSScreen, UInt32)? in
            guard let id = displayID(of: s), CGDisplayMirrorsDisplay(id) == kCGNullDirectDisplay else { return nil }
            return (s,id)
        }
        if screens.count > previousCount && d.bool(forKey: "resumeConnected") { paused = false }
        previousCount = screens.count
        let real = dockHold.update(realDockDisplay(), displays: screens.map { $0.1 }, trusted: AXIsProcessTrusted())
        let wanted = d.string(forKey: "displayUUID")
        let selected = screens.first { uuid($0.1) == wanted }?.1
        let targets = paused ? [] : mirrorTargets(screens.map { $0.1 }, real: real, selected: selected, all: d.bool(forKey: "allDisplays"))
        compactScreens = screens.filter { targets.contains($0.1) }
        let found = compactScreens.first { d.integer(forKey: "edge." + (uuid($0.1) ?? "")) == 0 }
        compactScreens.removeAll { $0.1 == found?.1 }
        compactPx = compactScreens.map { Int(ceil(tileSize(for: $0.1) * $0.0.backingScaleFactor)) }.max() ?? 0
        // Nur ein Dock am unteren Rand springt dem Zeiger hinterher.
        let bottomDock = (dockPref("orientation") as? String ?? "bottom") == "bottom"
        edge.protect(bottomDock && real != nil && (d.object(forKey: "keepDockInPlace") as? Bool ?? true) ? targets : [])
        if let (s, id) = found {
            if id != displayID { resetInteraction(); kick(); log("Display: \(s.localizedName)") }
            else if screensDirty { kick() }          // Auflösung oder Anordnung geändert
            screen = s; displayID = id
            if let cs = s.colorSpace?.cgColorSpace {
                let tag = (cs.name as String?) ?? s.colorSpace?.localizedName ?? "screen"
                if tag != colorSpaceTag { colorSpaceTag = tag; iconColorSpace = cs }
            }
            if !panel.isVisible { panel.orderFrontRegardless(); kick() }
        } else {
            if screen != nil {
                resetInteraction()
                log(paused ? "Docks hidden by the user" : targets.isEmpty ? "No second display: dock hidden" : "Compact panels only")
            }
            screen = nil; displayID = 0
            if panel.isVisible { panel.orderOut(nil) }
        }
        screensDirty = false
    }

    func applyGlassSettings() {
        CFPreferencesAppSynchronize(appDomain as CFString)
        let d = UserDefaults.standard
        let style = d.string(forKey: "glassStyle") ?? "regular"
        // Tönung 0.4: per Messung so dunkel wie das echte Dock (helle Stellen −25 %, Schwarz leicht angehoben)
        let tintDark = d.object(forKey: "glassTint") == nil ? 0.4 : d.double(forKey: "glassTint")
        // hell: per Messung grau 0.37 mit 0.35 (echtes Dock: dunkle Stellen 0.01→0.22, helle 0.80→0.71)
        let tintLight = d.object(forKey: "glassTintLight") == nil ? 0.35 : d.double(forKey: "glassTintLight")
        let tint = isDark ? tintDark : tintLight          // dunkel: schwarz getönt, hell: grau getönt
        let grayLight = d.object(forKey: "glassTintLightGray") == nil ? 0.37 : d.double(forKey: "glassTintLightGray")
        // Glas-Art von macOS: 2 = die des echten Docks (klar, mit Lichtbrechung am Rand), 0 = normales Glas
        let variant = d.object(forKey: "glassVariant") == nil ? 2 : d.integer(forKey: "glassVariant")
        let look = d.string(forKey: "glassAppearance") ?? "system"      // dark | light | system
        var extra = (d.dictionary(forKey: "glassInts") as? [String: Int]) ?? [:]
        if extra["set_adaptiveAppearance:"] == nil, let a = defaultAdaptive { extra["set_adaptiveAppearance:"] = a }
        let extraKey = extra.keys.sorted().map { "\($0)=\(extra[$0]!)" }.joined(separator: ",")
        let key = "\(style)|\(tint)|\(grayLight)|\(variant)|\(look)|\(extraKey)|\(isDark)"
        guard key != glassKey else { return }
        glassKey = key
        guard #available(macOS 26.0, *), let glass = glass as? NSGlassEffectView else {
            (self.glass as? NSVisualEffectView)?.appearance = NSAppearance(named: isDark ? .vibrantDark : .vibrantLight)
            log("Glass: frosted fallback (macOS before 26)")
            return
        }
        glass.style = style == "clear" ? .clear : .regular
        glass.tintColor = tint > 0 ? NSColor(white: isDark ? 0 : CGFloat(grayLight), alpha: CGFloat(tint)) : nil
        let useDark = look == "dark" || (look == "system" && isDark)
        glass.appearance = NSAppearance(named: useDark ? .darkAqua : .aqua)
        setPrivateInt(glass, "set_variant:", variant)
        for (sel, v) in extra { setPrivateInt(glass, sel, v) }
        log("Glass: \(style), variant \(variant), \(useDark ? "dark" : "light"), tint \(tint) \(extraKey)")
    }

    @objc func appearanceChanged() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.refreshSource() }
    }

    @objc func screensChanged() {
        screensDirty = true
        keeper.screensChanged()
        scheduleRefresh()
    }

    /// Die Kopie verschwindet oder wechselt den Bildschirm: nichts Angefangenes (Druck, Ziehen, Vergrößerung) mitnehmen.
    func resetInteraction() {
        holdTimer?.invalidate()
        cancelPull()
        pressedID = nil; dragPoint = nil; heldOpened = false
        hovering = false; p = 0
        edgeSince = nil; leaveSince = nil
        fullscreenOnScreen = false
        keeper.screensChanged()
    }

    @objc func scheduleRefresh() {
        guard !refreshPending else { return }
        refreshPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.refreshSource() }
    }

    @objc func refreshSource() {
        refreshPending = false
        if pullID != nil && NSEvent.pressedMouseButtons & 1 == 0 { cancelPull() }   // Loslassen verpasst
        CFPreferencesAppSynchronize(appDomain as CFString)
        let force = UserDefaults.standard.string(forKey: "forceAppearance")      // nur zum Testen: light | dark
        let dark = force == "light" ? false : force == "dark" ? true
            : NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        var modeChanged = false
        if dark != isDark || !colorsReady {
            isDark = dark; colorsReady = true; modeChanged = true
            panel.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            applyColors()
            log(dark ? "Appearance: dark" : "Appearance: light")
        }
        updateScreen()
        applyGlassSettings()
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        let tile = tileSize(for: displayID)
        let mag = dockBool("magnification", false)
        let large = CGFloat((dockPref("largesize") as? NSNumber)?.doubleValue ?? Double(tile * 1.6))
        let ah = dockBool("autohide", false)
        var changed = tile != baseTile || mag != magnifyOn || large != largeSize || ah != autohidePref
        baseTile = tile; magnifyOn = mag; largeSize = large; autohidePref = ah
        let sh = dockBool("showhidden", false), ind = dockBool("show-process-indicators", true)
        if sh != showHiddenPref || ind != indicatorsPref { changed = true }
        showHiddenPref = sh; indicatorsPref = ind
        launchAnimPref = dockBool("launchanim", true)
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        let theme = (CFPreferencesCopyAppValue("AppleIconAppearanceTheme" as CFString, kCFPreferencesAnyApplication) as? String) ?? ""
        if theme != iconTheme { iconTheme = theme; changed = true }
        // Aktivitätsanzeige: welches Dock-Symbol sie zeigt und wie oft sie misst
        CFPreferencesAppSynchronize("com.apple.ActivityMonitor" as CFString)
        let amType = (CFPreferencesCopyAppValue("IconType" as CFString, "com.apple.ActivityMonitor" as CFString) as? NSNumber)?.intValue ?? 0
        if amType != activityIconType { activityIconType = amType; changed = true }
        if amType == 6, NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.ActivityMonitor").first != nil {
            let period = (CFPreferencesCopyAppValue("UpdatePeriod" as CFString, "com.apple.ActivityMonitor" as CFString) as? NSNumber)?.doubleValue ?? 5
            cpu.tick(period: max(1, period))
        }

        let ax = axSpecs()
        let missed = sourceHold.misses
        if !sourceHold.hold(gotReal: ax != nil, trusted: AXIsProcessTrusted()) {
            if ax != nil && missed > 0 && missed < SourceHold.limit { log("Real Dock did not answer (\(missed)x), kept the last state") }
            let mode = ax != nil ? "real Dock (Accessibility)" : "Dock preferences file"
            if mode != lastMode { lastMode = mode; log("Source: \(mode)") }
            if apply(ax ?? plistSpecs()) { changed = true }
        }

        if showHiddenPref {
            for e in entries where e.kind == .app {
                let h = runningApp(e)?.isHidden ?? false
                if h != e.hiddenApp { e.hiddenApp = h; changed = true }
            }
        }
        let tf = trashIsFull(), day = Calendar.current.component(.day, from: Date())
        if tf != trashFull || day != calendarDay { trashFull = tf; calendarDay = day; changed = true }
        if modeChanged { changed = true }
        if screen == nil {                       // ohne Hauptkopie läuft keine Animation, die das aufräumt
            entries.filter { $0.target == 0 }.forEach { removeLayers($0) }
            entries.removeAll { $0.target == 0 }
            entries.forEach { $0.presence = 1 }
        }
        for e in entries where renderIcon(e) { changed = true }
        compactRefresh()
        if changed { kick() }
    }

    @discardableResult
    func apply(_ specs: [Spec]) -> Bool {
        var changed = false
        var old: [String: Entry] = [:]
        for e in entries { old[e.id] = e }
        var result: [Entry] = []
        var used = Set<String>()
        for s0 in specs {
            var s = s0
            var id = s0.id, k = 2
            while used.contains(id) { id = s0.id + "#\(k)"; k += 1 }
            s.id = id
            used.insert(id)
            if let e = old[id] {
                if e.running != s.running || e.badge != s.badge || e.title != s.title || e.url != s.url
                    || e.owner != s.owner || e.target != 1 {
                    changed = true
                }
                let badgeChanged = e.badge != s.badge
                if e.title != s.title { labelFor = nil }
                e.kind = s.kind; e.url = s.url; e.bundleID = s.bundleID; e.title = s.title
                e.running = s.running; e.badge = s.badge; e.ax = s.ax; e.owner = s.owner; e.target = 1
                if badgeChanged { updateBadge(e) }
                result.append(e)
            } else {
                let e = Entry(s)
                e.presence = firstLoad ? 1 : 0
                addLayers(e)
                applyColors(e)
                updateBadge(e)
                result.append(e)
                changed = true
            }
        }
        for (i, e) in entries.enumerated() where !used.contains(e.id) {
            if e.target != 0 { e.target = 0; changed = true }
            result.insert(e, at: min(i, result.count))
        }
        if result.map({ $0.id }) != entries.map({ $0.id }) { changed = true }
        entries = result
        firstLoad = false
        return changed
    }

    func addLayers(_ e: Entry) {
        guard let L = overlay.layer else { return }
        if e.kind == .separator {
            e.line.cornerRadius = 0.5
            L.addSublayer(e.line)
            return
        }
        e.icon.contentsGravity = .resizeAspect
        e.icon.minificationFilter = .trilinear
        e.icon.magnificationFilter = .linear
        L.addSublayer(e.icon)
        e.dark.backgroundColor = NSColor(white: 0, alpha: 0.42).cgColor
        e.darkMask.contentsGravity = .resizeAspect
        e.dark.mask = e.darkMask
        e.dark.isHidden = true
        e.dark.zPosition = 1
        L.addSublayer(e.dark)
        e.dot.cornerRadius = 2
        L.addSublayer(e.dot)
        e.badgeBG.backgroundColor = NSColor.systemRed.cgColor
        e.badgeBG.zPosition = 10
        e.badgeBG.isHidden = true
        e.badgeBG.shadowOpacity = 0.2
        e.badgeBG.shadowRadius = 1.5
        e.badgeBG.shadowOffset = CGSize(width: 0, height: -0.5)
        e.badgeText.alignmentMode = .center
        e.badgeText.foregroundColor = NSColor.white.cgColor
        e.badgeBG.addSublayer(e.badgeText)
        L.addSublayer(e.badgeBG)
    }

    func removeLayers(_ e: Entry) {
        [e.icon, e.dark, e.dot, e.badgeBG, e.line].forEach { $0.removeFromSuperlayer() }
    }

    func applyColors() {
        entries.forEach { applyColors($0) }
        labelBG.backgroundColor = (isDark ? NSColor(white: 0.12, alpha: 0.88) : NSColor(white: 0.97, alpha: 0.92)).cgColor
        labelBG.borderColor = (isDark ? NSColor(white: 1, alpha: 0.12) : NSColor(white: 0, alpha: 0.1)).cgColor
        labelText.foregroundColor = (isDark ? NSColor.white : NSColor.black).cgColor
    }

    func applyColors(_ e: Entry) {
        e.dot.backgroundColor = (isDark ? NSColor(white: 1, alpha: 0.8) : NSColor(white: 0, alpha: 0.6)).cgColor
        e.line.backgroundColor = (isDark ? NSColor(white: 1, alpha: 0.28) : NSColor(white: 0, alpha: 0.2)).cgColor
    }

    func updateBadge(_ e: Entry) {
        guard let b = e.badge else { e.badgeBG.isHidden = true; return }
        let h = round(renderBase * 0.375)
        let font = NSFont.systemFont(ofSize: h * 0.64, weight: .semibold)
        let tw = ceil((b as NSString).size(withAttributes: [.font: font]).width)
        let w = max(h, tw + h * 0.55)
        e.badgeBG.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        e.badgeBG.cornerRadius = h / 2
        e.badgeText.font = font
        e.badgeText.fontSize = font.pointSize
        e.badgeText.string = b
        e.badgeText.contentsScale = (screen?.backingScaleFactor ?? 1) * 2
        let lh = ceil(font.ascender - font.descender)
        e.badgeText.frame = CGRect(x: 0, y: (h - lh) / 2, width: w, height: lh)
    }

    /// Zeichnet das Symbol neu, wenn sich etwas geändert hat. Gibt true zurück, wenn neu gezeichnet wurde.
    func renderIcon(_ e: Entry) -> Bool {
        guard e.kind != .separator else { return false }
        let scale = screen?.backingScaleFactor ?? 1
        let pxRest = max(1, Int((renderBase * scale).rounded()))
        let pxBig = max(pxRest, compactPx, Int(ceil(max(largeSize, renderBase) * scale)))
        let isCal = e.bundleID == "com.apple.iCal"
        let isCPU = e.bundleID == "com.apple.ActivityMonitor" && e.running && activityIconType == 6
        let sizes = "|\(pxRest)|\(pxBig)|\(colorSpaceTag)|\(isDark)|\(iconTheme)"
        let key: String
        switch e.kind {
        case .trash: key = "trash|\(trashFull)" + sizes
        case .minimized: key = "min|\(e.owner?.path ?? "")|\(isDark)" + sizes
        default:
            key = (e.url?.path ?? e.id) + sizes + (isCal ? "|\(calendarDay)" : "") + (isCPU ? "|cpu\(cpu.version)" : "")
        }
        guard key != e.renderedKey else { return false }
        e.renderedKey = key
        var make: (Int) -> CGImage? = { _ in nil }
        if isCal {
            make = { calendarIcon(px: $0) }
        } else if isCPU {
            let samples = cpu.samples, slots = cpu.slots, dark = isDark
            make = { cpuHistoryIcon(samples, slots: slots, px: $0, dark: dark) }
        } else if e.kind == .trash {
            // durchsichtiger Glas-Papierkorb wie im echten Dock (macOS 26), sonst das alte Symbol
            let core = "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/"
            if let img = NSImage(contentsOfFile: core + (trashFull ? "FullTrashIcon.icns" : "TrashIcon.icns"))
                ?? NSImage(named: trashFull ? NSImage.trashFullName : NSImage.trashEmptyName) {
                make = { render(img, px: $0) }
            }
        } else if e.kind == .minimized {
            let appIcon = e.owner.map { NSWorkspace.shared.icon(forFile: $0.path) }
            let dark = isDark
            make = { minimizedIcon(appIcon, px: $0, dark: dark) }
        } else if let u = e.url {
            let img = NSWorkspace.shared.icon(forFile: u.path)
            make = { render(img, px: $0) }
        }
        let look = NSAppearance(named: isDark ? .darkAqua : .aqua) ?? NSApp.effectiveAppearance
        look.performAsCurrentDrawingAppearance {
            e.restImage = make(pxRest)
            e.bigImage = pxBig > pxRest ? make(pxBig) : e.restImage
        }
        e.showingBig = nil                       // Bild beim nächsten Zeichnen setzen
        return true
    }

    func runningApp(_ e: Entry) -> NSRunningApplication? {
        guard e.kind == .app else { return nil }
        if let b = e.bundleID, let a = NSRunningApplication.runningApplications(withBundleIdentifier: b).first { return a }
        guard let u = e.url else { return nil }
        return NSWorkspace.shared.runningApplications.first {
            $0.bundleURL?.standardizedFileURL.path == u.standardizedFileURL.path
        }
    }

    // MARK: Animation

    func kick() {
        if link?.isPaused == true {
            lastStep = CACurrentMediaTime()
            link?.isPaused = false
        }
    }

    @objc func idleCheck() {
        compactTick()
        guard link?.isPaused == true, slabRect.width > 0 else { return }
        let m = NSEvent.mouseLocation
        if fullyHidden {
            if atBottomEdge(m) { kick() } else { edgeSince = nil }
        } else if inZone(m) {
            kick()
        }
    }

    @objc func envTick() {
        guard screen != nil || !compactScreens.isEmpty, let windows = seenWindows() else { return }
        fullDisplays = fullscreenDisplays(windows, activeDisplays(), spaces: fullscreenUUIDs(spacesQuery()))
        guard let s = screen, slabRect.height > 0 else { return }
        let fs = fullDisplays.contains(displayID)
        let sinceDrag = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDragged)
        keeper.tick(windows, displayID: displayID, screen: s, reserved: bottomGap + restSlabH + windowMargin,
                    dragged: draggedWindow(windows, pointer: CGEvent(source: nil)?.location, sinceDrag: sinceDrag),
                    fix: !fs && !autohidePref && UserDefaults.standard.object(forKey: "keepWindowsClear") as? Bool ?? true)
        if fs != fullscreenOnScreen {
            fullscreenOnScreen = fs
            if fs && !hovering && pressedID == nil && !menuOpen && dragPoint == nil {
                revealTarget = 0; leaveSince = nil; edgeSince = nil      // sofort weg, wie das echte Dock
            }
            log(fs ? "Full screen on the dock display: hidden" : "Full screen ended: dock back")
            kick()
        }
    }

    /// Steht der Zeiger am unteren Rand unseres Bildschirms? Auf einem Bildschirm darunter zählt er nicht.
    func atBottomEdge(_ m: NSPoint) -> Bool {
        guard let sf = screen?.frame else { return false }
        return atPanelEdge(m, of: sf, side: 0, screens: NSScreen.screens.map { $0.frame })
    }

    func inZone(_ m: NSPoint) -> Bool {
        guard let sf = screen?.frame else { return false }
        guard m.x >= slabRect.minX, m.x <= slabRect.maxX, m.y >= sf.minY - 1 else { return false }
        let top = hovering ? max(slabRect.maxY, iconBaseY + maxSizeNow + 4) : slabRect.maxY
        return m.y <= top
    }

    @objc func step(_ l: CADisplayLink) {
        let now = CACurrentMediaTime()
        let dt = CGFloat(min(0.05, max(0.001, now - lastStep)))
        lastStep = now
        guard let sf = screen?.frame else { l.isPaused = true; return }

        let m = dragPoint ?? NSEvent.mouseLocation
        if !menuOpen {
            hovering = reveal > 0.3 && inZone(m)
            if hovering { hoverX = m.x }
        }

        // Ein-/Ausblenden (Vollbild oder „automatisch ausblenden“ im echten Dock)
        if autohide {
            if hovering || dragPoint != nil || menuOpen || pressedID != nil {
                revealTarget = 1; leaveSince = nil; edgeSince = nil
            } else if atBottomEdge(m) {
                leaveSince = nil
                if edgeSince == nil { edgeSince = now }
                if let t = edgeSince, now - t >= revealDelay { revealTarget = 1 }
            } else {
                edgeSince = nil
                if revealTarget > 0 {
                    if leaveSince == nil { leaveSince = now }
                    if let t = leaveSince, now - t >= hideDelay { revealTarget = 0; leaveSince = nil }
                }
            }
        } else {
            revealTarget = 1; edgeSince = nil; leaveSince = nil
        }
        reveal += (revealTarget - reveal) * (1 - exp(-dt / 0.07))
        if abs(revealTarget - reveal) < 0.004 { reveal = revealTarget }

        let tp: CGFloat = (hovering && magnifyOn) ? 1 : 0
        let tau: CGFloat = tp > p ? 0.06 : 0.09
        p += (tp - p) * (1 - exp(-dt / tau))
        if abs(tp - p) < 0.003 { p = tp }

        var animating = false
        for e in entries where e.presence != e.target {
            e.presence += (e.target - e.presence) * (1 - exp(-dt / 0.11))
            if abs(e.target - e.presence) < 0.01 { e.presence = e.target } else { animating = true }
        }
        let dead = entries.filter { $0.target == 0 && $0.presence == 0 }
        if !dead.isEmpty {
            dead.forEach { removeLayers($0) }
            entries.removeAll { $0.target == 0 && $0.presence == 0 }
        }

        var bouncing = false
        for e in entries {
            guard let b = e.bounceStart else { continue }
            if e.bounceEnd == nil {
                let ready = runningApp(e)?.isFinishedLaunching ?? false
                if ready || now - b > 12 {
                    let cycles = max(1, floor((now - b) / bouncePeriod) + 1)
                    e.bounceEnd = b + cycles * bouncePeriod
                }
            }
            if let end = e.bounceEnd, now >= end { e.bounceStart = nil; e.bounceEnd = nil } else { bouncing = true }
        }
        let flashing = entries.contains { now < $0.flashUntil }

        if fullyHidden {
            // Ganz ausgeblendet: Das Fenster bleibt als 1-pt-Streifen (leer, klickdurchlässig) bestehen.
            // Ein weggeräumtes Fenster bekommt keine Bildwiederholung mehr – dann käme das Dock nie zurück.
            let thin = NSRect(x: sf.minX, y: sf.minY, width: sf.width, height: 1)
            if panel.frame != thin {
                layoutAndDraw(expanded: true, now: now)          // Inhalt liegt jetzt ganz unter dem Rand
                labelBG.isHidden = true
                panel.setFrame(thin, display: false)
            }
            if !panel.ignoresMouseEvents { panel.ignoresMouseEvents = true }
            if !panel.isVisible { panel.orderFrontRegardless() }
            if !animating && !bouncing && edgeSince == nil { l.isPaused = true }   // idleCheck achtet auf den Rand
            return
        }
        if !panel.isVisible { panel.orderFrontRegardless() }

        let active = hovering || dragPoint != nil || menuOpen || pressedID != nil
        let expanded = active || p > 0 || bouncing || reveal < 1
        layoutAndDraw(expanded: expanded, now: now)
        let ignore = expanded && !active        // beim Ausklingen Klicks durchlassen
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
        let waitingToHide = autohide && revealTarget == 1
        if !expanded && !animating && !flashing && !waitingToHide { l.isPaused = true }
    }

    func slot(_ e: Entry, _ size: CGFloat) -> CGFloat { e.kind == .separator ? sepSlotK * renderBase : size + iconGapK * renderBase }

    func layoutAndDraw(expanded: Bool, now: CFTimeInterval) {
        guard let scr = screen else { return }
        let sf = scr.frame
        let n = entries.count

        // Symbolgröße ggf. verkleinern, damit alles passt (wie das echte Dock)
        var base = baseTile
        let iconCount = entries.filter { $0.kind != .separator }.reduce(CGFloat(0)) { $0 + $1.presence }
        let sepCount = entries.filter { $0.kind == .separator }.reduce(CGFloat(0)) { $0 + $1.presence }
        let avail = sf.width * 0.96 - 13                  // so breit wird das echte Dock höchstens (gemessen)
        let units = 2 * endPadK + iconCount * (1 + iconGapK) + sepCount * sepSlotK
        if iconCount > 0, units * base > avail { base = max(16, avail / units) }
        let large = magnifyOn ? max(base, largeSize) : base
        if abs(base - renderBase) > 0.01 {                // Ruhegröße geändert → Symbole passend neu zeichnen
            renderBase = base
            for e in entries { _ = renderIcon(e); updateBadge(e) }
        }
        let iconGap = iconGapK * base, endPad = endPadK * base
        let iconLift = iconLiftK * base, iconTopPad = iconTopPadK * base
        let scale = scr.backingScaleFactor
        let slabH = round(base + iconLift + iconTopPad)
        restSlabH = slabH
        let hideDY = (1 - reveal) * (bottomGap + slabH + 14)
        let slabY = sf.minY + bottomGap - hideDY
        iconBaseY = slabY + iconLift

        // Breiten in Ruhe und vergrößert
        var u = [CGFloat](repeating: 0, count: n)
        var w = u, sizes = u
        for i in 0..<n { u[i] = slot(entries[i], base) * entries[i].presence }
        let U = 2 * endPad + u.reduce(0, +)
        let U0 = round(sf.midX - U / 2)
        let R = magnifySlots * (base + iconGap)
        var acc = U0 + endPad
        for i in 0..<n {
            let e = entries[i]
            let c = acc + u[i] / 2
            acc += u[i]
            var s = base
            if e.kind != .separator && p > 0.0005 && large > base {
                let d = abs(hoverX - c) / R
                if d < 1 { s = base + (large - base) * (cos(.pi * d) + 1) / 2 * p }
            }
            sizes[i] = s
            w[i] = slot(e, s) * e.presence
        }
        var W = 2 * endPad + w.reduce(0, +)
        if W > sf.width - 8, W > U {                      // vergrößert breiter als der Bildschirm: weniger vergrößern
            let k = max(0, (sf.width - 8 - U) / (W - U))
            for i in 0..<n {
                sizes[i] = base + (sizes[i] - base) * k
                w[i] = slot(entries[i], sizes[i]) * entries[i].presence
            }
            W = 2 * endPad + w.reduce(0, +)
        }

        // Verankerung: der Punkt unter dem Zeiger bleibt unter dem Zeiger
        var M0 = U0 - (W - U) / 2
        if p > 0.0005 {
            if hoverX <= U0 + endPad { M0 = U0 }
            else if hoverX >= U0 + U - endPad { M0 = U0 + U - W }
            else {
                var L = U0 + endPad, Lm = endPad
                for i in 0..<n {
                    if hoverX < L + u[i] || i == n - 1 {
                        let phi = u[i] > 0 ? min(1, max(0, (hoverX - L) / u[i])) : 0
                        M0 = hoverX - (Lm + phi * w[i])
                        break
                    }
                    L += u[i]; Lm += w[i]
                }
            }
        }
        M0 = min(max(M0, sf.minX + 2), sf.maxX - 2 - W)
        slabRect = NSRect(x: round(M0), y: slabY, width: round(W), height: slabH)
        maxSizeNow = sizes.max() ?? base

        // Fenster: in Ruhe genau das Glas, sonst ein Streifen mit Platz nach oben
        let headroom = max(large - base, base * 0.6) + labelSpace
        let target = expanded
            ? NSRect(x: sf.minX, y: sf.minY, width: sf.width, height: bottomGap + slabH + headroom)
            : slabRect
        if panel.frame != target { panel.setFrame(target, display: false) }
        let ox = target.minX, oy = target.minY

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        overlay.frame = root.bounds
        glass.frame = slabRect.offsetBy(dx: -ox, dy: -oy)
        setGlassCorner(glass, min(24, slabH * 0.4))

        let pointer = dragPoint ?? NSEvent.mouseLocation
        var hovered: Entry?
        var x = M0 + endPad
        for i in 0..<n {
            let e = entries[i]
            let s = sizes[i]
            e.size = s; e.slotX = x; e.slotW = w[i]
            let cx = x + w[i] / 2
            if e.kind == .separator {
                e.line.frame = CGRect(x: round(cx) - ox, y: slabY + round(base * 0.18) - oy, width: 1, height: slabH - 2 * round(base * 0.18))
                e.line.opacity = Float(e.presence)
            } else {
                let ps = s * e.presence
                var by: CGFloat = 0
                if let b = e.bounceStart {
                    let ph = CGFloat((now - b).truncatingRemainder(dividingBy: bouncePeriod) / bouncePeriod)
                    by = base * 0.6 * 4 * ph * (1 - ph)
                }
                var r = CGRect(x: cx - ps / 2, y: iconBaseY + by, width: ps, height: ps)
                let wantBig = ps > renderBase + 0.5
                if !wantBig && abs(ps - renderBase) < 0.01 {   // in Ruhe auf ganze Pixel legen → scharf
                    r.origin.x = (r.origin.x * scale).rounded() / scale
                    r.origin.y = (r.origin.y * scale).rounded() / scale
                }
                if e.showingBig != wantBig {
                    e.showingBig = wantBig
                    let img = wantBig ? e.bigImage : e.restImage
                    e.icon.contents = img
                    e.darkMask.contents = img
                }
                e.iconRect = r
                let lr = r.offsetBy(dx: -ox, dy: -oy)
                e.icon.frame = lr
                let dim: CGFloat = dimmed(e) ? 0.5 : 1
                e.icon.opacity = pullID == e.id ? 0 : Float(min(1, e.presence * 1.3) * dim)
                e.dark.frame = lr
                e.darkMask.frame = CGRect(origin: .zero, size: lr.size)
                e.dark.isHidden = pullID == e.id || !(pressedID == e.id || now < e.flashUntil)
                let d: CGFloat = 4
                e.dot.frame = CGRect(x: cx - d / 2 - ox, y: slabY + round(base * 0.07) - oy, width: d, height: d)
                e.dot.isHidden = pullID == e.id || !indicatorsPref || !e.running || e.presence < 0.6
                if e.badge != nil && e.presence > 0.6 && pullID != e.id {
                    e.badgeBG.isHidden = false
                    let k = ps / base
                    e.badgeBG.setAffineTransform(CGAffineTransform(scaleX: k, y: k))
                    e.badgeBG.position = CGPoint(x: r.maxX - ps * 0.15 - ox, y: r.maxY - ps * 0.15 - oy)
                } else {
                    e.badgeBG.isHidden = true
                }
                if (hovering || dragPoint != nil) && !menuOpen && e.target > 0 &&
                    pointer.x >= x && pointer.x < x + w[i] { hovered = e }
            }
            x += w[i]
        }
        if let h = hovered, expanded, pullID == nil { showLabel(h, ox: ox, oy: oy, sf: sf) } else { labelBG.isHidden = true }
        CATransaction.commit()
    }

    func showLabel(_ e: Entry, ox: CGFloat, oy: CGFloat, sf: NSRect) {
        if labelFor != e.id {
            labelFor = e.id
            let font = NSFont.systemFont(ofSize: 13, weight: .medium)
            labelText.font = font
            labelText.fontSize = 13
            labelText.string = e.title
            labelText.contentsScale = max(2, screen?.backingScaleFactor ?? 1)
            let tw = ceil((e.title as NSString).size(withAttributes: [.font: font]).width)
            let h: CGFloat = 26
            labelBG.bounds = CGRect(x: 0, y: 0, width: tw + 22, height: h)
            let lh = ceil(font.ascender - font.descender)
            labelText.frame = CGRect(x: 0, y: (h - lh) / 2, width: tw + 22, height: lh)
        }
        let hw = labelBG.bounds.width / 2
        let cx = min(max(e.iconRect.midX, sf.minX + hw + 4), sf.maxX - hw - 4)
        labelBG.position = CGPoint(x: cx - ox, y: e.iconRect.maxY + 6 + labelBG.bounds.height / 2 - oy)
        labelBG.isHidden = e.title.isEmpty
    }

    // MARK: Maus & Tippen

    func entry(at pt: NSPoint) -> Entry? {
        guard pt.y <= iconBaseY + maxSizeNow + 6 else { return nil }   // nicht im leeren Bereich darüber
        return entries.first {
            $0.kind != .separator && $0.target > 0 && $0.presence > 0.5 && pt.x >= $0.slotX && pt.x < $0.slotX + $0.slotW
        }
    }

    func mouseDown(_ ev: NSEvent) {
        if ev.modifierFlags.contains(.control) { rightMouseDown(ev); return }
        cancelPull()
        pressPoint = panel.convertPoint(toScreen: ev.locationInWindow)
        pressedID = entry(at: pressPoint)?.id
        // gedrückt halten öffnet das Menü – wie im echten Dock (und praktisch beim Tippen)
        holdTimer?.invalidate()
        heldOpened = false
        if let id = pressedID {
            let t = Timer(timeInterval: holdDelay, repeats: false) { [weak self] _ in
                guard let self = self, self.pressedID == id,
                      let e = self.entries.first(where: { $0.id == id }), e.kind != .separator else { return }
                self.heldOpened = true
                self.pressedID = nil
                self.showMenu(e)
            }
            RunLoop.main.add(t, forMode: .common)       // läuft auch, während die Maustaste gedrückt ist
            holdTimer = t
        }
        kick()
    }

    // MARK: Symbol herausziehen = aus dem Dock entfernen

    /// Entfernen geht wie im echten Dock: nicht beim Finder und nicht bei Apps, die nur da sind, weil sie laufen.
    func removableTile(_ e: Entry) -> (key: String, index: Int)? {
        guard let t = dockTile(kind: e.kind, url: e.url, bundleID: e.bundleID) else { return nil }
        return t.key == "recent-apps" && e.running ? nil : t
    }

    /// Weit genug vom Dock weg oder über dem Papierkorb?
    func pullRemoves(_ pt: NSPoint) -> Bool {
        if entry(at: pt)?.kind == .trash { return true }
        guard let sf = screen?.frame else { return false }
        return pt.y > slabRect.maxY + renderBase * 0.8 || pt.x < sf.minX || pt.x > sf.maxX
    }

    func mouseDragged(_ ev: NSEvent) {
        kick()
        let pt = panel.convertPoint(toScreen: ev.locationInWindow)
        if pullID == nil {
            guard !heldOpened, let id = pressedID, hypot(pt.x - pressPoint.x, pt.y - pressPoint.y) > 10,
                  let e = entries.first(where: { $0.id == id }), removableTile(e) != nil else { return }
            holdTimer?.invalidate()
            pullID = id
            pullGhost = PullGhost(image: e.bigImage ?? e.restImage, side: max(renderBase, 48),
                                  level: NSWindow.Level(rawValue: panel.level.rawValue + 1),
                                  scale: screen?.backingScaleFactor ?? 2)
        }
        pullGhost?.move(to: pt, removing: pullRemoves(pt))
    }

    func cancelPull() {
        guard pullID != nil || pullGhost != nil else { return }
        pullID = nil
        pressedID = nil
        pullGhost?.orderOut(nil)
        pullGhost = nil
        kick()
    }

    func removeFromDock(_ e: Entry) {
        guard let tile = removableTile(e) else { return }
        guard removeDockTile(tile) else { log("Remove from Dock failed: \(e.title)"); return }
        log("Removed from Dock: \(e.title)")
        if !e.running { e.target = 0 }                 // läuft die App noch, bleibt sie bis zum Beenden stehen
        restartDock()
        kick()
    }

    /// Läuft nur oder steht unter „zuletzt benutzt“: lässt sich fest ins Dock legen.
    func canKeepInDock(_ e: Entry) -> Bool {
        guard e.kind == .app, e.url != nil, e.bundleID != "com.apple.finder" else { return false }
        return dockTile(kind: e.kind, url: e.url, bundleID: e.bundleID)?.key != "persistent-apps"
    }

    func keepInDock(_ e: Entry) {
        guard canKeepInDock(e), let u = e.url else { return }
        guard addDockTile(url: u, bundleID: e.bundleID, title: e.title) else { log("Keep in Dock failed: \(e.title)"); return }
        log("Kept in Dock: \(e.title)")
        restartDock()
        kick()
    }

    func emptyTrashFromMenu(_ e: Entry) {
        guard let ax = e.ax else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = emptyTrash(ax)
            DispatchQueue.main.async {
                log(ok ? "Empty Trash chosen" : "Empty Trash failed, opening the Trash instead")
                if !ok { NSWorkspace.shared.open(trashURL) }
            }
        }
    }

    func mouseUp(_ ev: NSEvent) {
        holdTimer?.invalidate()
        if let id = pullID {
            let remove = pullRemoves(panel.convertPoint(toScreen: ev.locationInWindow))
            cancelPull()
            if remove, let e = entries.first(where: { $0.id == id }) { removeFromDock(e) }
            return
        }
        if heldOpened { heldOpened = false; pressedID = nil; kick(); return }
        let pt = panel.convertPoint(toScreen: ev.locationInWindow)
        let id = pressedID
        pressedID = nil
        kick()
        guard let id = id, let e = entry(at: pt), e.id == id else { return }
        activate(e, mods: ev.modifierFlags)
    }

    func activate(_ e: Entry, mods: NSEvent.ModifierFlags = []) {
        e.flashUntil = CACurrentMediaTime() + 0.18
        kick()
        // Cmd-Klick: im Finder zeigen (wie im echten Dock)
        if mods.contains(.command) && !mods.contains(.option) {
            if let u = e.kind == .minimized ? e.owner : e.url { NSWorkspace.shared.activateFileViewerSelecting([u]) }
            return
        }
        switch e.kind {
        case .folder, .file:
            if let u = e.url { NSWorkspace.shared.open(u) }   // kein Stapel-Popup auf dem anderen Bildschirm
        case .trash:
            if !axPress(e.ax) { NSWorkspace.shared.open(trashURL) }
        case .minimized:
            if !axPress(e.ax) { restoreMinimized(e) }
        case .app:
            let target = runningApp(e)
            let wasRunning = target != nil
            if mods.contains(.option) {
                let front = NSWorkspace.shared.frontmostApplication
                if mods.contains(.command) {
                    // Wahl-Cmd-Klick: alle anderen ausblenden
                    for a in NSWorkspace.shared.runningApplications
                    where a.activationPolicy == .regular && a.processIdentifier != target?.processIdentifier {
                        a.hide()
                    }
                } else if let f = front, f.processIdentifier == target?.processIdentifier {
                    f.hide(); return                       // Wahl-Klick auf die aktive App: ausblenden
                } else {
                    front?.hide()                          // Wahl-Klick: bisherige App ausblenden
                }
            }
            if !axPress(e.ax), let u = e.url {
                let cfg = NSWorkspace.OpenConfiguration()
                cfg.activates = true
                NSWorkspace.shared.openApplication(at: u, configuration: cfg) { _, err in
                    if let err = err { log("Launch failed \(u.lastPathComponent): \(err.localizedDescription)") }
                }
            }
            if !wasRunning && launchAnimPref { e.bounceStart = CACurrentMediaTime(); e.bounceEnd = nil }
        case .separator:
            break
        }
    }

    func restoreMinimized(_ e: Entry) {
        guard let owner = e.owner,
              let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleURL == owner }) else { return }
        for (t, w, mini) in windowsOf(app) where mini && t == e.title {
            raise(w, app: app, minimized: true, dockItem: nil)
            return
        }
    }

    // MARK: Menü (Rechtsklick / lang drücken)

    func rightMouseDown(_ ev: NSEvent) {
        guard let e = entry(at: panel.convertPoint(toScreen: ev.locationInWindow)) else { return }
        showMenu(e)
    }

    func windowsOf(_ app: NSRunningApplication) -> [(String, AXUIElement, Bool)] {
        guard AXIsProcessTrusted() else { return [] }
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.3)
        guard let wins = axCopy(ax, kAXWindowsAttribute) as? [AXUIElement] else { return [] }
        var out: [(String, AXUIElement, Bool)] = []
        for w in wins {
            let sub = axCopy(w, kAXSubroleAttribute) as? String ?? ""
            guard sub == kAXStandardWindowSubrole || sub == kAXDialogSubrole,
                  let t = axCopy(w, kAXTitleAttribute) as? String, !t.isEmpty else { continue }
            let mini = (axCopy(w, kAXMinimizedAttribute) as? NSNumber)?.boolValue ?? false
            out.append((t, w, mini))
        }
        return out
    }

    // Ersetzbar, damit die Prüfungen keine echten Apps anfassen.
    var press = axPress, reopen = openApp

    /// Holt ein gewähltes Fenster samt App nach vorn, am liebsten mit einem Druck aufs echte Dock: Dabei behält es den
    /// Fokus. Über openApplication bekommt ihn sonst oft das zuletzt benutzte Fenster auf einem anderen Bildschirm.
    func raise(_ win: AXUIElement, app: NSRunningApplication, minimized: Bool, dockItem: AXUIElement?) {
        if minimized { AXUIElementSetAttributeValue(win, kAXMinimizedAttribute as CFString, kCFBooleanFalse) }
        AXUIElementSetAttributeValue(win, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(win, kAXRaiseAction as CFString)
        if !press(dockItem) { reopen(app) }
    }

    func buildMenu(for e: Entry) -> NSMenu? {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menuActions.removeAll()
        @discardableResult
        func add(_ title: String, _ f: @escaping () -> Void) -> NSMenuItem {
            let a = MenuAction(f)
            menuActions.append(a)
            let it = NSMenuItem(title: title, action: #selector(MenuAction.run), keyEquivalent: "")
            it.target = a
            menu.addItem(it)
            return it
        }
        switch e.kind {
        case .separator:
            return nil
        case .trash:
            add(L("Open", "Öffnen")) { NSWorkspace.shared.open(trashURL) }
            if e.ax != nil {                                // geht nur über das echte Dock (Bedienungshilfen)
                menu.addItem(.separator())
                add(L("Empty Trash", "Papierkorb entleeren")) { [weak self] in self?.emptyTrashFromMenu(e) }.isEnabled = trashIsFull()
            }
        case .minimized:
            add(L("Open", "Öffnen")) { [weak self] in self?.activate(e) }
        case .folder, .file:
            guard let u = e.url else { return nil }
            add(L("Open", "Öffnen")) { NSWorkspace.shared.open(u) }
            add(L("Show in Finder", "Im Finder zeigen")) { NSWorkspace.shared.activateFileViewerSelecting([u]) }
        case .app:
            if let app = runningApp(e) {
                let wins = windowsOf(app)
                for (title, win, mini) in wins {
                    add(title) { [weak self] in self?.raise(win, app: app, minimized: mini, dockItem: e.ax) }
                }
                if !wins.isEmpty { menu.addItem(.separator()) }
                if let u = e.url { add(L("Show in Finder", "Im Finder zeigen")) { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
                menu.addItem(.separator())
                if app.isHidden { add(L("Show", "Einblenden")) { _ = app.unhide() } }
                else { add(L("Hide", "Ausblenden")) { _ = app.hide() } }
                let quit = add(L("Quit", "Beenden")) { _ = app.terminate() }
                quit.keyEquivalentModifierMask = []
                let force = add(L("Force Quit", "Sofort beenden")) { _ = app.forceTerminate() }
                force.keyEquivalentModifierMask = [.option]
                force.isAlternate = true
            } else {
                add(L("Open", "Öffnen")) { [weak self] in self?.activate(e) }
                if let u = e.url { add(L("Show in Finder", "Im Finder zeigen")) { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
            }
        }
        let keep = canKeepInDock(e), removable = removableTile(e) != nil
        if keep || removable { menu.addItem(.separator()) }
        if keep { add(L("Keep in Dock", "Im Dock behalten")) { [weak self] in self?.keepInDock(e) } }
        if removable {
            add(L("Remove from Dock", "Aus dem Dock entfernen")) { [weak self] in self?.removeFromDock(e) }
        }
        return menu
    }

    /// Menü neben einem Symbol in einem kompakten Dock.
    func showMenu(_ e: Entry, beside button: NSView, side: Int) {
        guard let menu = buildMenu(for: e), let win = button.window else { return }
        let icon = win.convertToScreen(button.convert(button.bounds, to: nil))
        menu.popUp(positioning: nil, at: menuCorner(side: side, icon: icon, menu: visibleSize(menu)), in: nil)
    }

    func showMenu(_ e: Entry) {
        guard let menu = buildMenu(for: e) else { return }
        menuOpen = true
        hovering = true
        layoutAndDraw(expanded: true, now: CACurrentMediaTime())
        let f = panel.frame
        let pt = NSPoint(x: e.iconRect.midX - f.minX, y: e.iconRect.maxY + 4 - f.minY)
        menu.popUp(positioning: nil, at: pt, in: root)
        menuOpen = false
        kick()
    }

    // MARK: Dateien ziehen

    func dragUpdate(_ s: NSDraggingInfo) -> NSDragOperation {
        let pt = panel.convertPoint(toScreen: s.draggingLocation)
        dragPoint = pt
        kick()
        guard let e = entry(at: pt) else { pressedID = nil; return [] }
        let op = dropOperation(e.kind)
        pressedID = op == [] ? nil : e.id
        return op
    }

    func dragEnd() {
        dragPoint = nil
        pressedID = nil
        kick()
    }

    func drop(_ s: NSDraggingInfo) -> Bool {
        let pt = panel.convertPoint(toScreen: s.draggingLocation)
        defer { dragEnd() }
        guard let e = entry(at: pt) else { return false }
        return receive(droppedFiles(s), on: e)
    }

    /// Öffnet Dateien mit einer App oder legt sie in den Papierkorb.
    func receive(_ urls: [URL], on e: Entry,
                 toTrash: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }) -> Bool {
        guard !urls.isEmpty else { return false }
        switch e.kind {
        case .app:
            guard let appURL = e.url else { return false }
            let wasRunning = runningApp(e) != nil
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = true
            NSWorkspace.shared.open(urls, withApplicationAt: appURL, configuration: cfg, completionHandler: nil)
            if !wasRunning && launchAnimPref { e.bounceStart = CACurrentMediaTime(); e.bounceEnd = nil }
            return true
        case .trash:
            var moved = 0
            for u in urls {
                do { try toTrash(u); moved += 1 }
                catch let e as NSError { log("Move to Trash failed: \(e.domain) \(e.code)") }
            }
            if moved > 0 && moved < urls.count { NSSound.beep() }     // ein Teil blieb liegen
            return moved > 0                         // sonst gleitet alles sichtbar zurück
        default:
            return false
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = DockController()
app.delegate = controller
app.run()
