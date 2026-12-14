// Draws the DockTwin logo (vector, CoreGraphics) and writes:
//   assets/AppIcon.icns, assets/logo-1024.png, assets/logo-256.png
// Run: swift scripts/make-icon.swift   (from the repo root)
import AppKit

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

func roundedRect(_ r: CGRect, _ rad: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil)
}

/// The logo on a 1024 canvas. `full` = with the macOS icon margin (824 squircle), else edge to edge.
func drawLogo(_ c: CGContext, size: CGFloat, full: Bool = true) {
    let s = size / 1024
    c.saveGState()
    c.scaleBy(x: s, y: s)
    let body = full ? CGRect(x: 100, y: 100, width: 824, height: 824) : CGRect(x: 0, y: 0, width: 1024, height: 1024)
    let k = body.width / 824                           // inner scale
    func R(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: body.minX + x * k, y: body.minY + y * k, width: w * k, height: h * k)
    }

    // icon shadow
    if full {
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.35))
        c.addPath(roundedRect(body, 185 * k)); c.setFillColor(color(0x2B3FE0)); c.fillPath()
        c.restoreGState()
    }
    // background: deep blue to violet
    c.saveGState()
    c.addPath(roundedRect(body, 185 * k)); c.clip()
    let bg = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                        colors: [color(0x5FB2FF), color(0x3D63FF), color(0x6A35E8)] as CFArray,
                        locations: [0, 0.5, 1])!
    c.drawLinearGradient(bg, start: CGPoint(x: body.minX, y: body.maxY), end: CGPoint(x: body.maxX, y: body.minY), options: [])
    // soft light from the top
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [color(0xFFFFFF, 0.28), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    c.drawRadialGradient(glow, startCenter: CGPoint(x: body.midX, y: body.maxY), startRadius: 0,
                         endCenter: CGPoint(x: body.midX, y: body.maxY), endRadius: 620 * k, options: [])

    // the twin (back dock, an echo of the front one)
    let back = R(132, 470, 560, 136)
    c.addPath(roundedRect(back, 68 * k)); c.setFillColor(color(0xFFFFFF, 0.20)); c.fillPath()
    c.addPath(roundedRect(back.insetBy(dx: 1.5 * k, dy: 1.5 * k), 66.5 * k))
    c.setStrokeColor(color(0xFFFFFF, 0.55)); c.setLineWidth(3 * k); c.strokePath()
    for i in 0..<4 {
        let t = R(170 + CGFloat(i) * 126, 500, 92, 76)
        c.addPath(roundedRect(CGRect(x: t.minX, y: t.minY, width: t.width, height: t.width * 0.83), 24 * k))
        c.setFillColor(color(0xFFFFFF, 0.42)); c.fillPath()
    }

    // the front dock: frosted white glass with app tiles
    let front = R(92, 236, 640, 168)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -14 * k), blur: 36 * k, color: color(0x1A0F5C, 0.45))
    c.addPath(roundedRect(front, 84 * k)); c.setFillColor(color(0xFFFFFF, 0.92)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(roundedRect(front, 84 * k)); c.clip()
    let sheen = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [color(0xFFFFFF, 1), color(0xE3E9FF, 1)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(sheen, start: CGPoint(x: 0, y: front.maxY), end: CGPoint(x: 0, y: front.minY), options: [])
    c.restoreGState()
    let tiles: [(UInt32, UInt32)] = [(0xFF7A6B, 0xFF4F6D), (0xFFD25A, 0xFFAA2C), (0x3FE0AE, 0x14B886), (0x56B8FF, 0x2F6BFF)]
    for (i, tc) in tiles.enumerated() {
        let t = R(134 + CGFloat(i) * 144, 280, 124, 104)
        let sq = CGRect(x: t.minX, y: t.minY, width: t.width, height: t.width * 0.84)
        c.saveGState()
        c.addPath(roundedRect(sq, 30 * k)); c.clip()
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [color(tc.0), color(tc.1)] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: sq.maxY), end: CGPoint(x: 0, y: sq.minY), options: [])
        c.restoreGState()
        if i == 0 || i == 2 {                                  // running dots
            let d = 12 * k
            c.addEllipse(in: CGRect(x: sq.midX - d / 2, y: front.minY + 12 * k, width: d, height: d))
            c.setFillColor(color(0x2A2F6B, 0.55)); c.fillPath()
        }
    }
    c.restoreGState()
    c.restoreGState()
}

func png(size: Int, full: Bool = true) -> Data {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    drawLogo(c, size: CGFloat(size), full: full)
    let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let assets = URL(fileURLWithPath: "assets")
try? fm.createDirectory(at: assets, withIntermediateDirectories: true)
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? fm.removeItem(at: iconset)
try! fm.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! png(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! png(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", assets.appendingPathComponent("AppIcon.icns").path]
try! p.run(); p.waitUntilExit()
try! png(size: 1024).write(to: assets.appendingPathComponent("logo-1024.png"))
try! png(size: 256).write(to: assets.appendingPathComponent("logo-256.png"))
try! png(size: 1080, full: false).write(to: assets.appendingPathComponent("logo-square-1080.png"))   // profile picture
print("icon written, iconutil exit \(p.terminationStatus)")
