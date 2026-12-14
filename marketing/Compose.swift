// Scene composition: a laptop (with the real Dock) next to a monitor (with DockTwin).
import AppKit

struct SetupState {
    var twin: CGFloat = 1                 // DockTwin on the monitor: 0 = not there, 1 = fully shown
    var real: CGFloat = 1                 // real Dock on the laptop
    var hoverMon: CGFloat? = nil          // magnification focus on the monitor dock, 0…1 across the dock
    var hoverLap: CGFloat? = nil
    var magAmount: CGFloat = 1
    var dark = true
    var hue = 0
    var tiles = defaultTiles
    var badgeScale: [Int: CGFloat] = [:]
    var bounce: [Int: CGFloat] = [:]
    var grow: [Int: CGFloat] = [:]
    var cursorMon: CGPoint? = nil         // cursor position as fraction of the monitor screen
    var touchMon: (CGPoint, CGFloat)? = nil
    var fullscreen: CGFloat = 0           // a window growing to full screen on the monitor
    var labels: (String, String)? = nil   // captions under the laptop and the monitor
    var showWindows = true
    var dockScale: CGFloat = 1          // bigger docks for phone-sized videos
    var showLaptop = true
}

struct SetupResult {
    var lapScreen = CGRect.zero, monScreen = CGRect.zero
    var monDock: [CGRect] = [], lapDock: [CGRect] = []
}

func drawWindowCard(_ c: CGContext, _ r: CGRect, dark: Bool, accent: UInt32, alpha: CGFloat = 1) {
    guard alpha > 0.01, r.width > 10 else { return }
    c.saveGState()
    c.setAlpha(alpha)
    c.setShadow(offset: CGSize(width: 0, height: r.width * 0.02), blur: r.width * 0.06, color: rgb(0x000000, 0.4))
    let rad = min(r.width, r.height) * 0.05
    c.addPath(rr(r, rad)); c.setFillColor(dark ? rgb(0x1C1E2B, 0.96) : rgb(0xFAFBFF, 0.97)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.setAlpha(alpha)
    let bar = r.height * 0.09
    for i in 0..<3 {
        let d = bar * 0.38
        c.addEllipse(in: CGRect(x: r.minX + bar * 0.5 + CGFloat(i) * d * 1.6, y: r.minY + bar / 2 - d / 2, width: d, height: d))
        c.setFillColor(dark ? rgb(0x4A4D5E) : rgb(0xCDD1DD)); c.fillPath()
    }
    // content: a hero block and some lines
    let inner = CGRect(x: r.minX + r.width * 0.06, y: r.minY + bar * 1.6, width: r.width * 0.88, height: r.height - bar * 2.4)
    c.addPath(rr(CGRect(x: inner.minX, y: inner.minY, width: inner.width, height: inner.height * 0.42), rad * 0.6))
    c.setFillColor(rgb(accent, 0.85)); c.fillPath()
    for i in 0..<4 {
        let w = inner.width * [0.9, 0.75, 0.82, 0.5][i]
        c.addPath(rr(CGRect(x: inner.minX, y: inner.minY + inner.height * (0.52 + CGFloat(i) * 0.12), width: w,
                            height: inner.height * 0.055), 3))
        c.setFillColor(dark ? rgb(0x3A3D50) : rgb(0xDDE1EC)); c.fillPath()
    }
    c.restoreGState()
}

@discardableResult
func drawSetup(_ cv: Canvas, _ area: CGRect, _ st: SetupState, vertical: Bool = false) -> SetupResult {
    let c = cv.c
    var res = SetupResult()
    var lapR: CGRect, monR: CGRect
    if vertical {
        let mw = area.width
        monR = CGRect(x: area.minX, y: area.minY, width: mw, height: mw * 0.58)
        let lw = area.width * 0.62
        lapR = CGRect(x: area.midX - lw / 2, y: monR.maxY + monR.height * 0.32, width: lw, height: lw * 0.66)
    } else {
        let mw = area.width * 0.58
        let mh = mw * 0.58
        monR = CGRect(x: area.maxX - mw, y: area.minY, width: mw, height: mh)
        let lw = area.width * 0.38
        let lh = lw * 0.66
        lapR = CGRect(x: area.minX, y: monR.maxY + mh * 0.195 - lh, width: lw, height: lh)   // stands on the same desk
    }
    // monitor
    let mon = drawMonitor(c, monR, dark: st.dark, hue: st.hue)
    res.monScreen = mon
    c.saveGState()
    c.addRect(mon); c.clip()
    if st.showWindows {
        drawWindowCard(c, CGRect(x: mon.minX + mon.width * 0.08, y: mon.minY + mon.height * 0.1, width: mon.width * 0.5,
                                 height: mon.height * 0.6), dark: st.dark, accent: 0x3D63FF)
        drawWindowCard(c, CGRect(x: mon.minX + mon.width * 0.5, y: mon.minY + mon.height * 0.2, width: mon.width * 0.42,
                                 height: mon.height * 0.52), dark: st.dark, accent: 0xFF6B6B)
    }
    if st.fullscreen > 0 {
        let f = easeInOut(st.fullscreen)
        let start = CGRect(x: mon.minX + mon.width * 0.5, y: mon.minY + mon.height * 0.2, width: mon.width * 0.42, height: mon.height * 0.52)
        let r = CGRect(x: lerp(start.minX, mon.minX, f), y: lerp(start.minY, mon.minY, f),
                       width: lerp(start.width, mon.width, f), height: lerp(start.height, mon.height, f))
        drawWindowCard(c, r, dark: st.dark, accent: 0xFF6B6B)
    }
    let mTile = mon.width * 0.05 * st.dockScale
    let slabH = mTile * 1.32
    let up = easeOut(st.twin)
    let mBottom = mon.maxY - mTile * 0.12 + (1 - up) * slabH * 1.5
    res.monDock = drawDock(cv, tiles: st.tiles, centerX: mon.midX, bottom: mBottom, tile: mTile,
                           hoverX: st.hoverMon.map { mon.midX + ($0 - 0.5) * CGFloat(st.tiles.count) * mTile * 1.12 },
                           magAmount: st.magAmount, style: DockStyle(dark: st.dark), alpha: clamp(st.twin * 1.6),
                           badgeScale: st.badgeScale, bounce: st.bounce, grow: st.grow)
    if let p = st.cursorMon { drawCursor(c, at: CGPoint(x: mon.minX + mon.width * p.x, y: mon.minY + mon.height * p.y), size: mon.width * 0.03) }
    if let (p, t) = st.touchMon { drawTouch(c, at: CGPoint(x: mon.minX + mon.width * p.x, y: mon.minY + mon.height * p.y), size: mon.width * 0.03, t: t) }
    c.restoreGState()

    if st.showLaptop {
        // laptop
        let lap = drawLaptop(c, lapR, dark: st.dark, hue: st.hue)
        res.lapScreen = lap
        c.saveGState()
        c.addRect(lap); c.clip()
        if st.showWindows {
            drawWindowCard(c, CGRect(x: lap.minX + lap.width * 0.1, y: lap.minY + lap.height * 0.1, width: lap.width * 0.62,
                                     height: lap.height * 0.6), dark: st.dark, accent: 0x18B97E)
        }
        let lTile = lap.width * 0.075 * st.dockScale
        let lBottom = lap.maxY - lTile * 0.12 + (1 - easeOut(st.real)) * lTile * 2
        res.lapDock = drawDock(cv, tiles: st.tiles, centerX: lap.midX, bottom: lBottom, tile: lTile,
                               hoverX: st.hoverLap.map { lap.midX + ($0 - 0.5) * CGFloat(st.tiles.count) * lTile * 1.12 },
                               style: DockStyle(dark: st.dark), alpha: clamp(st.real * 1.6), badgeScale: st.badgeScale,
                               bounce: st.bounce, grow: st.grow)
        c.restoreGState()

    }
    if let (a, b) = st.labels {
        let fs = monR.width * 0.032
        text(cv, a, CGRect(x: lapR.minX, y: lapR.maxY + fs * 0.8, width: lapR.width, height: fs * 2), size: fs,
             weight: "DemiBold", color: 0xFFFFFF, alpha: 0.6)
        text(cv, b, CGRect(x: monR.minX, y: monR.maxY + monR.height * 0.22, width: monR.width, height: fs * 2), size: fs,
             weight: "DemiBold", color: 0x8FB6FF, alpha: 1)
    }
    return res
}
