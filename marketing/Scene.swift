// Shared drawing for DockTwin marketing images and videos (CoreGraphics, top-left coordinates).
// Illustrations only: generic app tiles and an abstract wallpaper, no real screen content.
import AppKit

// MARK: - Basics

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func rr(_ r: CGRect, _ rad: CGFloat) -> CGPath {
    let k = min(rad, min(r.width, r.height) / 2)
    return CGPath(roundedRect: r, cornerWidth: k, cornerHeight: k, transform: nil)
}

func gradient(_ cols: [UInt32], _ locs: [CGFloat]? = nil, alpha: CGFloat = 1) -> CGGradient {
    CGGradient(colorsSpace: srgb, colors: cols.map { rgb($0, alpha) } as CFArray, locations: locs)!
}

func clamp(_ x: CGFloat, _ a: CGFloat = 0, _ b: CGFloat = 1) -> CGFloat { min(b, max(a, x)) }
func easeOut(_ t: CGFloat) -> CGFloat { let u = clamp(t); return 1 - pow(1 - u, 3) }
func easeInOut(_ t: CGFloat) -> CGFloat { let u = clamp(t); return u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2 }
func spring(_ t: CGFloat) -> CGFloat {             // overshoots a little, like a bounce-in
    let u = clamp(t); return 1 - exp(-6 * u) * cos(10 * u)
}
func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
func phase(_ t: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { clamp((t - a) / (b - a)) }

/// A bitmap context with top-left origin, plus the matching NSGraphicsContext for text.
final class Canvas {
    let w: Int, h: Int
    let c: CGContext
    let ns: NSGraphicsContext
    init(_ w: Int, _ h: Int) {
        self.w = w; self.h = h
        c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: srgb,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: 1, y: -1)
        c.interpolationQuality = .high
        c.setShouldAntialias(true)
        ns = NSGraphicsContext(cgContext: c, flipped: true)
    }
    func image() -> CGImage { c.makeImage()! }
    func png(_ url: URL) {
        let rep = NSBitmapImageRep(cgImage: image())
        try! rep.representation(using: .png, properties: [:])!.write(to: url)
    }
    func clear(_ col: UInt32) {
        c.setFillColor(rgb(col)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
    }
}

// MARK: - Text

func font(_ size: CGFloat, _ weight: String = "Bold") -> NSFont {
    NSFont(name: "AvenirNext-\(weight)", size: size) ?? NSFont.boldSystemFont(ofSize: size)
}

/// Draws text centered (or left) in a box; returns the used height.
@discardableResult
func text(_ cv: Canvas, _ s: String, _ box: CGRect, size: CGFloat, weight: String = "Bold", color: UInt32 = 0xFFFFFF,
          alpha: CGFloat = 1, align: NSTextAlignment = .center, lineHeight: CGFloat = 1.08, highlight: (String, UInt32)? = nil) -> CGFloat {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = cv.ns
    let p = NSMutableParagraphStyle()
    p.alignment = align
    p.lineHeightMultiple = lineHeight
    let f = font(size, weight)
    let col = NSColor(cgColor: rgb(color, alpha))!
    let a = NSMutableAttributedString(string: s, attributes: [.font: f, .foregroundColor: col, .paragraphStyle: p,
                                                              .kern: -size * 0.01])
    if let (word, hc) = highlight, let r = s.range(of: word) {
        a.addAttribute(.foregroundColor, value: NSColor(cgColor: rgb(hc, alpha))!, range: NSRange(r, in: s))
    }
    let bounds = a.boundingRect(with: CGSize(width: box.width, height: 10_000), options: [.usesLineFragmentOrigin])
    a.draw(with: CGRect(x: box.minX, y: box.minY, width: box.width, height: bounds.height + 4), options: [.usesLineFragmentOrigin])
    NSGraphicsContext.restoreGraphicsState()
    return bounds.height
}

func pill(_ cv: Canvas, _ s: String, center: CGPoint, size: CGFloat, bg: UInt32, fg: UInt32 = 0xFFFFFF, alpha: CGFloat = 1) {
    let f = font(size, "DemiBold")
    let tw = (s as NSString).size(withAttributes: [.font: f]).width
    let r = CGRect(x: center.x - tw / 2 - size * 0.8, y: center.y - size * 0.95, width: tw + size * 1.6, height: size * 1.9)
    cv.c.addPath(rr(r, r.height / 2)); cv.c.setFillColor(rgb(bg, alpha)); cv.c.fillPath()
    text(cv, s, CGRect(x: r.minX, y: r.minY + size * 0.33, width: r.width, height: r.height), size: size, weight: "DemiBold",
         color: fg, alpha: alpha)
}

// MARK: - App tiles (generic, own designs)

enum Glyph { case circle, bars, play, chat, note, grid, spark, folder }

struct Tile {
    var top: UInt32, bottom: UInt32, glyph: Glyph
    var running = false
    var badge: Int? = nil
}

let defaultTiles: [Tile] = [
    Tile(top: 0x5BC0FF, bottom: 0x2F6BFF, glyph: .circle, running: true),
    Tile(top: 0xFF8A65, bottom: 0xFF4F6D, glyph: .play, running: true),
    Tile(top: 0x7CF2B0, bottom: 0x18B97E, glyph: .chat, running: true, badge: 3),
    Tile(top: 0xFFD45E, bottom: 0xFFA21F, glyph: .note),
    Tile(top: 0xC08BFF, bottom: 0x7A3CF0, glyph: .spark, running: true),
    Tile(top: 0x4A4F63, bottom: 0x1E2130, glyph: .bars, running: true),
    Tile(top: 0xFF9BD2, bottom: 0xE0459B, glyph: .grid),
    Tile(top: 0x8FE3FF, bottom: 0x2BA6D9, glyph: .folder),
]

func drawGlyph(_ c: CGContext, _ g: Glyph, _ r: CGRect) {
    let s = r.width
    c.setFillColor(rgb(0xFFFFFF, 0.95)); c.setStrokeColor(rgb(0xFFFFFF, 0.95))
    c.setLineWidth(s * 0.07); c.setLineCap(.round); c.setLineJoin(.round)
    let cx = r.midX, cy = r.midY
    switch g {
    case .circle:
        c.addEllipse(in: CGRect(x: cx - s * 0.24, y: cy - s * 0.24, width: s * 0.48, height: s * 0.48)); c.strokePath()
        c.addEllipse(in: CGRect(x: cx - s * 0.07, y: cy - s * 0.07, width: s * 0.14, height: s * 0.14)); c.fillPath()
    case .bars:
        for (i, hgt) in [0.22, 0.38, 0.3, 0.46].enumerated() {
            let x = cx - s * 0.24 + CGFloat(i) * s * 0.155
            c.addPath(rr(CGRect(x: x, y: cy + s * 0.22 - s * hgt, width: s * 0.09, height: s * hgt), s * 0.045)); c.fillPath()
        }
    case .play:
        c.move(to: CGPoint(x: cx - s * 0.13, y: cy - s * 0.2)); c.addLine(to: CGPoint(x: cx + s * 0.21, y: cy))
        c.addLine(to: CGPoint(x: cx - s * 0.13, y: cy + s * 0.2)); c.closePath(); c.fillPath()
    case .chat:
        c.addPath(rr(CGRect(x: cx - s * 0.25, y: cy - s * 0.2, width: s * 0.5, height: s * 0.34), s * 0.12)); c.fillPath()
        c.move(to: CGPoint(x: cx - s * 0.12, y: cy + s * 0.12)); c.addLine(to: CGPoint(x: cx - s * 0.18, y: cy + s * 0.25))
        c.addLine(to: CGPoint(x: cx + s * 0.02, y: cy + s * 0.12)); c.closePath(); c.fillPath()
    case .note:
        c.addEllipse(in: CGRect(x: cx - s * 0.2, y: cy + s * 0.06, width: s * 0.2, height: s * 0.16)); c.fillPath()
        c.addRect(CGRect(x: cx - s * 0.035, y: cy - s * 0.24, width: s * 0.065, height: s * 0.4)); c.fillPath()
        c.move(to: CGPoint(x: cx, y: cy - s * 0.24)); c.addQuadCurve(to: CGPoint(x: cx + s * 0.2, y: cy - s * 0.06),
                                                                         control: CGPoint(x: cx + s * 0.18, y: cy - s * 0.24)); c.strokePath()
    case .grid:
        for i in 0..<3 { for j in 0..<3 {
            c.addEllipse(in: CGRect(x: cx - s * 0.21 + CGFloat(i) * s * 0.155, y: cy - s * 0.21 + CGFloat(j) * s * 0.155,
                                    width: s * 0.11, height: s * 0.11)); c.fillPath() } }
    case .spark:
        let p = CGMutablePath()
        for i in 0..<8 {
            let a = CGFloat(i) * .pi / 4 - .pi / 2
            let rad = i % 2 == 0 ? s * 0.27 : s * 0.09
            let pt = CGPoint(x: cx + cos(a) * rad, y: cy + sin(a) * rad)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath(); c.addPath(p); c.fillPath()
    case .folder:
        c.addPath(rr(CGRect(x: cx - s * 0.26, y: cy - s * 0.16, width: s * 0.22, height: s * 0.12), s * 0.04)); c.fillPath()
        c.addPath(rr(CGRect(x: cx - s * 0.26, y: cy - s * 0.1, width: s * 0.52, height: s * 0.32), s * 0.06)); c.fillPath()
    }
}

func drawTile(_ c: CGContext, _ t: Tile, _ r: CGRect, alpha: CGFloat = 1) {
    c.saveGState()
    c.setAlpha(alpha)
    c.setShadow(offset: CGSize(width: 0, height: r.width * 0.04), blur: r.width * 0.12, color: rgb(0x000000, 0.28))
    c.addPath(rr(r, r.width * 0.225)); c.setFillColor(rgb(t.bottom)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.addPath(rr(r, r.width * 0.225)); c.clip()
    c.drawLinearGradient(gradient([t.top, t.bottom]), start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: [])
    c.resetClip()
    drawGlyph(c, t.glyph, r)
    c.restoreGState()
}

func drawBadge(_ cv: Canvas, _ n: Int, at p: CGPoint, size: CGFloat, scale: CGFloat = 1) {
    guard scale > 0.01 else { return }
    let d = size * scale
    cv.c.saveGState()
    cv.c.setShadow(offset: CGSize(width: 0, height: d * 0.05), blur: d * 0.2, color: rgb(0x000000, 0.3))
    cv.c.addEllipse(in: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
    cv.c.setFillColor(rgb(0xFF3B30)); cv.c.fillPath()
    cv.c.restoreGState()
    text(cv, "\(n)", CGRect(x: p.x - d / 2, y: p.y - d * 0.36, width: d, height: d), size: d * 0.58, weight: "DemiBold")
}

// MARK: - Dock

struct DockStyle {
    var dark = true
}

/// Draws a glass dock. `hoverX` = magnification focus (nil = none), `mag` = max scale (e.g. 1.6).
/// Returns the tile rects (for cursors, badges, etc.).
@discardableResult
func drawDock(_ cv: Canvas, tiles: [Tile], centerX: CGFloat, bottom: CGFloat, tile: CGFloat, hoverX: CGFloat? = nil,
              mag: CGFloat = 1.7, magAmount: CGFloat = 1, style: DockStyle = DockStyle(), alpha: CGFloat = 1,
              badgeScale: [Int: CGFloat] = [:], bounce: [Int: CGFloat] = [:], grow: [Int: CGFloat] = [:]) -> [CGRect] {
    let c = cv.c
    guard alpha > 0.001, !tiles.isEmpty else { return [] }
    let gap = tile * 0.12, pad = tile * 0.16
    // rest layout to find tile centers
    let restW = CGFloat(tiles.count) * tile + CGFloat(tiles.count - 1) * gap
    var centers: [CGFloat] = []
    for i in tiles.indices { centers.append(centerX - restW / 2 + tile / 2 + CGFloat(i) * (tile + gap)) }
    var sizes = Array(repeating: tile, count: tiles.count)
    if let hx = hoverX {
        for i in tiles.indices {
            let d = abs(centers[i] - hx) / (tile * 2.6)
            let f = d < 1 ? (cos(d * .pi) + 1) / 2 : 0
            sizes[i] = tile * (1 + (mag - 1) * f * magAmount)
        }
    }
    for (i, g) in grow where i < sizes.count { sizes[i] *= clamp(g, 0, 2) }   // a tile popping in
    let totalW = sizes.reduce(0, +) + CGFloat(tiles.count - 1) * gap
    let slabH = tile + pad * 2
    let slab = CGRect(x: centerX - totalW / 2 - pad, y: bottom - slabH, width: totalW + pad * 2, height: slabH)

    c.saveGState()
    c.setAlpha(alpha)
    // glass slab
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: tile * 0.08), blur: tile * 0.5, color: rgb(0x000000, 0.35))
    c.addPath(rr(slab, slabH * 0.38))
    c.setFillColor(style.dark ? rgb(0x15172A, 0.42) : rgb(0xF4F6FF, 0.55)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(rr(slab, slabH * 0.38)); c.clip()
    c.drawLinearGradient(gradient([0xFFFFFF, 0xFFFFFF], alpha: 0.0), start: .zero, end: CGPoint(x: 0, y: 1), options: [])
    let sheen = CGGradient(colorsSpace: srgb, colors: [rgb(0xFFFFFF, style.dark ? 0.18 : 0.45), rgb(0xFFFFFF, 0.02)] as CFArray,
                           locations: [0, 1])!
    c.drawLinearGradient(sheen, start: CGPoint(x: 0, y: slab.minY), end: CGPoint(x: 0, y: slab.midY), options: [])
    c.restoreGState()
    c.addPath(rr(slab.insetBy(dx: 0.75, dy: 0.75), slabH * 0.38 - 0.75))
    c.setStrokeColor(rgb(0xFFFFFF, style.dark ? 0.32 : 0.7)); c.setLineWidth(max(1, tile * 0.02)); c.strokePath()

    // tiles, bottom-aligned, growing upward
    var rects: [CGRect] = []
    var x = slab.minX + pad
    for (i, t) in tiles.enumerated() {
        let s = sizes[i]
        let lift = (bounce[i] ?? 0) * tile * 0.5
        let r = CGRect(x: x, y: bottom - pad - s - lift, width: s, height: s)
        if s > 1 { drawTile(c, t, r) }
        if t.running {
            let d = max(3, tile * 0.075)
            c.addEllipse(in: CGRect(x: r.midX - d / 2, y: bottom - pad * 0.55 - d / 2, width: d, height: d))
            c.setFillColor(style.dark ? rgb(0xFFFFFF, 0.85) : rgb(0x1B1D2B, 0.7)); c.fillPath()
        }
        rects.append(r)
        x += s + gap
    }
    for (i, t) in tiles.enumerated() {
        guard let n = t.badge else { continue }
        let r = rects[i]
        drawBadge(cv, n, at: CGPoint(x: r.maxX - r.width * 0.12, y: r.minY + r.width * 0.12), size: r.width * 0.36,
                  scale: badgeScale[i] ?? 1)
    }
    c.restoreGState()
    return rects
}

// MARK: - Devices

/// Abstract wallpaper: soft color blobs.
func drawWallpaper(_ c: CGContext, _ r: CGRect, dark: Bool = true, hue: Int = 0) {
    c.saveGState()
    c.addRect(r); c.clip()
    let base: [UInt32] = dark ? [0x0E1330, 0x1B1550] : [0xDDE6FF, 0xF3E8FF]
    c.drawLinearGradient(gradient(base), start: CGPoint(x: r.minX, y: r.minY), end: CGPoint(x: r.maxX, y: r.maxY), options: [])
    let blobs: [(CGFloat, CGFloat, CGFloat, UInt32)] = hue == 0
        ? [(0.18, 0.3, 0.55, 0x3D63FF), (0.8, 0.2, 0.5, 0x8B3CF0), (0.6, 0.85, 0.6, 0x16B8C9), (0.1, 0.9, 0.4, 0xFF5C8A)]
        : [(0.25, 0.25, 0.6, 0xFF7A59), (0.85, 0.35, 0.5, 0xFF3D7F), (0.5, 0.9, 0.6, 0x6A35E8), (0.05, 0.75, 0.35, 0xFFC145)]
    for (fx, fy, fr, col) in blobs {
        let p = CGPoint(x: r.minX + r.width * fx, y: r.minY + r.height * fy)
        let g = CGGradient(colorsSpace: srgb, colors: [rgb(col, dark ? 0.75 : 0.5), rgb(col, 0)] as CFArray, locations: [0, 1])!
        c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r.width * fr, options: [])
    }
    c.restoreGState()
}

/// External monitor. Returns the screen rect.
@discardableResult
func drawMonitor(_ c: CGContext, _ r: CGRect, dark: Bool = true, hue: Int = 0) -> CGRect {
    let bez = r.width * 0.018
    // stand
    c.setFillColor(rgb(0x2A2D3A))
    let neck = CGRect(x: r.midX - r.width * 0.06, y: r.maxY - 2, width: r.width * 0.12, height: r.height * 0.16)
    c.fill(neck)
    c.addPath(rr(CGRect(x: r.midX - r.width * 0.17, y: neck.maxY - 4, width: r.width * 0.34, height: r.height * 0.035), 6))
    c.setFillColor(rgb(0x3A3E4E)); c.fillPath()
    // body
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: r.width * 0.02), blur: r.width * 0.05, color: rgb(0x000000, 0.45))
    c.addPath(rr(r, r.width * 0.022)); c.setFillColor(rgb(0x0A0B10)); c.fillPath()
    c.restoreGState()
    let scr = r.insetBy(dx: bez, dy: bez)
    drawWallpaper(c, scr, dark: dark, hue: hue)
    return scr
}

/// Laptop (screen + base). Returns the screen rect.
@discardableResult
func drawLaptop(_ c: CGContext, _ r: CGRect, dark: Bool = true, hue: Int = 0) -> CGRect {
    let lid = CGRect(x: r.minX + r.width * 0.07, y: r.minY, width: r.width * 0.86, height: r.height * 0.92)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: r.width * 0.02), blur: r.width * 0.05, color: rgb(0x000000, 0.45))
    c.addPath(rr(lid, r.width * 0.03)); c.setFillColor(rgb(0x0A0B10)); c.fillPath()
    c.restoreGState()
    let scr = lid.insetBy(dx: r.width * 0.018, dy: r.width * 0.018)
    drawWallpaper(c, scr, dark: dark, hue: hue)
    // base
    let base = CGRect(x: r.minX, y: lid.maxY, width: r.width, height: r.height * 0.06)
    c.saveGState(); c.addPath(rr(base, base.height * 0.5)); c.clip()
    c.drawLinearGradient(gradient([0xD5D9E3, 0x8D93A3]), start: CGPoint(x: 0, y: base.minY), end: CGPoint(x: 0, y: base.maxY), options: [])
    c.restoreGState()
    c.addPath(rr(CGRect(x: r.midX - r.width * 0.08, y: base.minY, width: r.width * 0.16, height: base.height * 0.35), 4))
    c.setFillColor(rgb(0x7A7F8F)); c.fillPath()
    return scr
}

/// Simple arrow cursor.
func drawCursor(_ c: CGContext, at p: CGPoint, size: CGFloat) {
    let s = size
    let path = CGMutablePath()
    path.move(to: p)
    path.addLine(to: CGPoint(x: p.x, y: p.y + s))
    path.addLine(to: CGPoint(x: p.x + s * 0.27, y: p.y + s * 0.76))
    path.addLine(to: CGPoint(x: p.x + s * 0.45, y: p.y + s * 1.12))
    path.addLine(to: CGPoint(x: p.x + s * 0.6, y: p.y + s * 1.05))
    path.addLine(to: CGPoint(x: p.x + s * 0.42, y: p.y + s * 0.7))
    path.addLine(to: CGPoint(x: p.x + s * 0.75, y: p.y + s * 0.7))
    path.closeSubpath()
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: s * 0.05), blur: s * 0.15, color: rgb(0x000000, 0.4))
    c.addPath(path); c.setFillColor(rgb(0x000000)); c.fillPath()
    c.restoreGState()
    c.addPath(path); c.setStrokeColor(rgb(0xFFFFFF)); c.setLineWidth(s * 0.06); c.setLineJoin(.round); c.strokePath()
}

/// A touch ripple (for the touch screen scene).
func drawTouch(_ c: CGContext, at p: CGPoint, size: CGFloat, t: CGFloat) {
    let r = size * (0.5 + 0.7 * t)
    c.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    c.setFillColor(rgb(0xFFFFFF, 0.35 * (1 - t))); c.fillPath()
    let d = size * 0.6
    c.addEllipse(in: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
    c.setFillColor(rgb(0xFFFFFF, 0.8 * (1 - t * 0.5))); c.fillPath()
}

/// The logo (same design as the app icon), drawn into a square.
func drawLogo(_ c: CGContext, _ r: CGRect) {
    let k = r.width / 824
    func R(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {   // y measured from the bottom in the icon
        CGRect(x: r.minX + x * k, y: r.maxY - (y + h) * k, width: w * k, height: h * k)
    }
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: 12 * k), blur: 40 * k, color: rgb(0x000000, 0.4))
    c.addPath(rr(r, 185 * k)); c.setFillColor(rgb(0x3D63FF)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(rr(r, 185 * k)); c.clip()
    c.drawLinearGradient(gradient([0x5FB2FF, 0x3D63FF, 0x6A35E8], [0, 0.5, 1]), start: CGPoint(x: r.minX, y: r.minY),
                         end: CGPoint(x: r.maxX, y: r.maxY), options: [])
    let back = R(132, 470, 560, 136)
    c.addPath(rr(back, 68 * k)); c.setFillColor(rgb(0xFFFFFF, 0.2)); c.fillPath()
    c.addPath(rr(back, 68 * k)); c.setStrokeColor(rgb(0xFFFFFF, 0.55)); c.setLineWidth(3 * k); c.strokePath()
    for i in 0..<4 {
        let t = R(170 + CGFloat(i) * 126, 500, 92, 76)
        c.addPath(rr(CGRect(x: t.minX, y: t.maxY - t.width * 0.83, width: t.width, height: t.width * 0.83), 24 * k))
        c.setFillColor(rgb(0xFFFFFF, 0.42)); c.fillPath()
    }
    let front = R(92, 236, 640, 168)
    c.addPath(rr(front, 84 * k)); c.setFillColor(rgb(0xF4F6FF)); c.fillPath()
    let cols: [(UInt32, UInt32)] = [(0xFF7A6B, 0xFF4F6D), (0xFFD25A, 0xFFAA2C), (0x3FE0AE, 0x14B886), (0x56B8FF, 0x2F6BFF)]
    for (i, tc) in cols.enumerated() {
        let t = R(134 + CGFloat(i) * 144, 280, 124, 104)
        let sq = CGRect(x: t.minX, y: t.maxY - t.width * 0.84, width: t.width, height: t.width * 0.84)
        c.saveGState(); c.addPath(rr(sq, 30 * k)); c.clip()
        c.drawLinearGradient(gradient([tc.0, tc.1]), start: CGPoint(x: 0, y: sq.minY), end: CGPoint(x: 0, y: sq.maxY), options: [])
        c.restoreGState()
    }
    c.restoreGState()
}

/// Dark studio background with a soft glow.
func drawStage(_ cv: Canvas, glow: UInt32 = 0x3D63FF, glow2: UInt32 = 0x7A3CF0) {
    let c = cv.c
    let w = CGFloat(cv.w), h = CGFloat(cv.h)
    c.drawLinearGradient(gradient([0x07080F, 0x0D1024]), start: .zero, end: CGPoint(x: 0, y: h), options: [])
    for (p, col, rad) in [(CGPoint(x: w * 0.2, y: h * 0.25), glow, w * 0.9), (CGPoint(x: w * 0.9, y: h * 0.75), glow2, w * 0.8)] {
        let g = CGGradient(colorsSpace: srgb, colors: [rgb(col, 0.32), rgb(col, 0)] as CFArray, locations: [0, 1])!
        c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: rad, options: [])
    }
}
