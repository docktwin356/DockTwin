// Renders the vertical promo videos (1080 × 1920, 30 fps, H.264) for TikTok, Reels and Shorts.
// Renders silent; bin/mix then adds voice-over, music and sound effects (see mix/main.swift).
// If audio/timing.json exists, each video is stretched so its scenes line up with its voice-over:
// the file maps scene time (the times written below) to video time, piecewise linearly.
import AppKit
import AVFoundation

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "out")
let W = 1080, H = 1920, FPS: Int32 = 30

// MARK: - Helpers

/// Text that slides up and fades in at `a`, fades out at `b`.
func animText(_ cv: Canvas, _ s: String, _ box: CGRect, size: CGFloat, t: CGFloat, a: CGFloat, b: CGFloat,
              weight: String = "Bold", color: UInt32 = 0xFFFFFF, hi: (String, UInt32)? = nil) {
    let inP = easeOut(phase(t, a, a + 0.35))
    let outP = b > 0 ? phase(t, b - 0.25, b) : 0
    let alpha = inP * (1 - outP)
    guard alpha > 0.01 else { return }
    cv.c.saveGState()
    cv.c.translateBy(x: 0, y: (1 - inP) * 40 - outP * 20)
    text(cv, s, box, size: size, weight: weight, color: color, alpha: alpha, highlight: hi)
    cv.c.restoreGState()
}

func endCard(_ cv: Canvas, t: CGFloat, start: CGFloat, de: Bool) {
    let p = phase(t, start, start + 0.6)
    guard p > 0 else { return }
    let c = cv.c
    c.saveGState()
    c.setFillColor(rgb(0x07080F, easeOut(p) * 0.94)); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
    c.restoreGState()
    let s = spring(phase(t, start + 0.1, start + 0.9))
    let side: CGFloat = 340 * s
    if side > 1 { drawLogo(c, CGRect(x: 540 - side / 2, y: 560 - side / 2, width: side, height: side)) }
    animText(cv, "DockTwin", CGRect(x: 60, y: 780, width: 960, height: 140), size: 120, t: t, a: start + 0.35, b: 0)
    animText(cv, de ? "Kostenlos & Open Source für den Mac" : "Free & open source for Mac", CGRect(x: 60, y: 930, width: 960, height: 80),
             size: 48, t: t, a: start + 0.55, b: 0, weight: "Medium", color: 0xC9D6FF)
    let q = easeOut(phase(t, start + 0.8, start + 1.2))
    if q > 0.01 {
        pill(cv, "github.com/docktwin356/DockTwin", center: CGPoint(x: 540, y: 1110), size: 40, bg: 0x3D63FF, alpha: q)
        text(cv, de ? "Link in der Bio" : "Link in bio", CGRect(x: 60, y: 1185, width: 960, height: 60), size: 38,
             weight: "DemiBold", alpha: q * 0.75)
    }
}

let only = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ""      // e.g. "video4" renders only those

/// Scene time → video time anchors per file name (without .mp4), written by `bin/mix --plan`.
let timing: [String: [String: [Double]]] = {
    guard let d = try? Data(contentsOf: URL(fileURLWithPath: "audio/timing.json")),
          let j = try? JSONSerialization.jsonObject(with: d) as? [String: [String: [Double]]] else { return [:] }
    return j
}()

/// Maps video time back to scene time along the anchors (both lists start at 0 and end at the durations).
func sceneTime(_ tv: Double, video: [Double], scene: [Double]) -> Double {
    for k in 1..<video.count where tv <= video[k] || k == video.count - 1 {
        let span = video[k] - video[k - 1]
        let f = span > 0 ? min(1, max(0, (tv - video[k - 1]) / span)) : 0
        return scene[k - 1] + (scene[k] - scene[k - 1]) * f
    }
    return tv
}

func render(_ name: String, seconds: Double, _ frame: (Canvas, CGFloat) -> Void) {
    if !only.isEmpty && !name.contains(only) { return }
    let warp = timing[String(name.dropLast(4))]
    let seconds = warp?["video"]?.last ?? seconds
    let url = outDir.appendingPathComponent(name)
    try? FileManager.default.removeItem(at: url)
    let writer = try! AVAssetWriter(outputURL: url, fileType: .mp4)
    let settings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 10_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                                          AVVideoMaxKeyFrameIntervalKey: 30],
        AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                    AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                    AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W,
        kCVPixelBufferHeightKey as String: H])
    writer.add(input)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)
    let n = Int(seconds * Double(FPS))
    let cv = Canvas(W, H)
    for i in 0..<n {
        var t = CGFloat(i) / CGFloat(FPS)
        if let v = warp?["video"], let sc = warp?["scene"] { t = CGFloat(sceneTime(Double(t), video: v, scene: sc)) }
        cv.c.saveGState()
        frame(cv, t)
        cv.c.restoreGState()
        let img = cv.image()
        while !input.isReadyForMoreMediaData { usleep(2000) }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
        guard let buf = pb else { continue }
        CVPixelBufferLockBaseAddress(buf, [])
        let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: W, height: H, bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: srgb,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        CVPixelBufferUnlockBaseAddress(buf, [])
        adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: FPS))
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
    print("\(name): \(writer.status == .completed ? "ok" : "FAILED \(String(describing: writer.error))")")
}

let sceneArea = CGRect(x: 90, y: 700, width: 900, height: 900)

// MARK: - 1) Meet DockTwin (10 s)

for de in [false, true] {
    render("video1-meet-docktwin-\(de ? "de" : "en").mp4", seconds: 10) { cv, t in
        drawStage(cv)
        var st = SetupState()
        st.dockScale = 1.3
        st.twin = phase(t, 2.8, 3.6)
        if t < 2.6 {                                            // looking for the dock on the monitor
            let wig = sin(t * 7) * 0.08
            st.cursorMon = CGPoint(x: lerp(0.7, 0.5 + wig, easeInOut(phase(t, 0.3, 1.2))), y: lerp(0.45, 0.95, easeInOut(phase(t, 0.3, 1.2))))
        } else if t >= 5.2 && t < 7.9 {                         // magnification sweep
            let sweep = easeInOut(phase(t, 5.4, 7.6))
            st.hoverMon = lerp(0.05, 0.95, sweep)
            st.magAmount = easeOut(phase(t, 5.2, 5.6))
            st.cursorMon = CGPoint(x: 0.5 + (lerp(0.05, 0.95, sweep) - 0.5) * 0.45, y: 0.9)
        } else if t >= 3.6 && t < 5.2 {
            st.cursorMon = CGPoint(x: 0.5, y: lerp(0.95, 0.75, easeOut(phase(t, 3.6, 4.4))))
        }
        let pop = phase(t, 6.4, 7.0)
        st.badgeScale = [2: t < 6.4 ? 0 : spring(pop)]
        drawSetup(cv, sceneArea, st, vertical: true)
        let box = CGRect(x: 60, y: 210, width: 960, height: 420)
        animText(cv, de ? "macOS zeigt dein Dock nur auf EINEM Bildschirm." : "macOS shows your Dock on ONE screen only.",
                 box, size: 92, t: t, a: 0.2, b: 2.6, hi: (de ? "EINEM" : "ONE", 0xFF7A6B))
        animText(cv, de ? "Das ist DockTwin." : "Meet DockTwin.", box.offsetBy(dx: 0, dy: 60), size: 110, t: t, a: 2.7, b: 5.2,
                 hi: ("DockTwin", 0x8FB6FF))
        animText(cv, de ? "Gleiche Apps.\nGleiches Glas.\nLive." : "Same apps.\nSame glass.\nLive.", box, size: 100, t: t, a: 5.25, b: 7.9,
                 hi: ("Live.", 0x8FB6FF))
        endCard(cv, t: t, start: 7.9, de: de)
    }
}

// MARK: - 2) POV hook (9 s)

for de in [false, true] {
    render("video2-pov-\(de ? "de" : "en").mp4", seconds: 9) { cv, t in
        drawStage(cv, glow: 0x7A3CF0, glow2: 0x3D63FF)
        var st = SetupState()
        st.dockScale = 1.3
        st.twin = phase(t, 3.4, 4.2)
        if t < 3.3 { st.cursorMon = CGPoint(x: 0.5 + sin(t * 5) * 0.12, y: 0.93) }
        let b = phase(t, 4.6, 5.6)                               // an app launches: bounces on both docks
        st.bounce = [1: t > 4.6 && t < 5.6 ? abs(sin(b * .pi * 2)) * (1 - b) : 0]
        st.badgeScale = [2: t < 5.4 ? 0 : spring(phase(t, 5.4, 6.0))]
        st.hoverMon = t > 4.4 && t < 6.2 ? 0.2 : nil
        st.magAmount = easeOut(phase(t, 4.4, 4.8)) * (1 - phase(t, 5.9, 6.2))
        drawSetup(cv, sceneArea, st, vertical: true)
        let box = CGRect(x: 60, y: 190, width: 960, height: 460)
        animText(cv, de ? "POV: Du hast einen zweiten Monitor …" : "POV: you got a second monitor…", box, size: 86, t: t, a: 0.1, b: 3.3)
        animText(cv, de ? "… und das Dock bleibt auf dem Laptop." : "…and the Dock stays on the laptop.",
                 box.offsetBy(dx: 0, dy: 250), size: 70, t: t, a: 1.3, b: 3.3, weight: "DemiBold", color: 0xFF9A8B)
        animText(cv, de ? "Eine kostenlose App\nlöst das." : "One free app\nfixes it.", box, size: 104, t: t, a: 3.4, b: 6.4,
                 hi: (de ? "kostenlose" : "free", 0x8FB6FF))
        endCard(cv, t: t, start: 6.4, de: de)
    }
}

// MARK: - 3) Feature reel (12.5 s)

for de in [false, true] {
    let titles = de
        ? ["Folgt deinem Dock live", "Hell & Dunkel", "Verschwindet im Vollbild", "Perfekt für Touch-Monitore"]
        : ["Follows your Dock live", "Light & dark mode", "Hides in full screen", "Made for touch screens"]
    render("video3-features-\(de ? "de" : "en").mp4", seconds: 12.5) { cv, t in
        drawStage(cv, glow: 0x16B8C9, glow2: 0x7A3CF0)
        var st = SetupState()
        st.dockScale = 1.3
        let seg = Int(t / 2.4), local = t - CGFloat(seg) * 2.4
        switch seg {
        case 0:                                              // a new app pops into both docks
            st.tiles = defaultTiles + [Tile(top: 0xFFB36B, bottom: 0xFF6A2C, glyph: .spark, running: true)]
            st.grow = [8: spring(phase(local, 0.7, 1.4))]
        case 1:                                              // light/dark switch
            st.dark = local < 1.2
        case 2:                                              // full screen: dock slides away, comes back
            st.fullscreen = phase(local, 0.3, 0.9) * (1 - phase(local, 1.7, 2.2))
            st.twin = 1 - phase(local, 0.4, 0.8) + phase(local, 1.8, 2.2)
        case 3:                                              // touch: tap, bounce
            let tp = phase(local, 0.5, 1.0)
            if local > 0.5 && local < 1.0 { st.touchMon = (CGPoint(x: 0.555, y: 0.9), tp) }
            let b = phase(local, 0.6, 1.8)
            st.bounce = [4: local > 0.6 && local < 1.8 ? abs(sin(b * .pi * 2)) * (1 - b) : 0]
            st.hoverMon = 0.62
            st.magAmount = easeOut(phase(local, 0.2, 0.5))
        default: break
        }
        if seg < 4 {
            drawSetup(cv, sceneArea, st, vertical: true)
            if seg == 1, local > 1.1, local < 1.35 {         // flash on the switch
                cv.c.setFillColor(rgb(0xFFFFFF, 0.25 * (1 - abs(local - 1.2) / 0.15)))
                cv.c.fill(CGRect(x: 0, y: 0, width: W, height: H))
            }
            let label = "\(seg + 1)/4"
            animText(cv, label, CGRect(x: 60, y: 220, width: 960, height: 60), size: 40, t: local, a: 0.0, b: 2.4,
                     weight: "DemiBold", color: 0x8FB6FF)
            animText(cv, titles[seg], CGRect(x: 60, y: 290, width: 960, height: 360), size: 96, t: local, a: 0.05, b: 2.4)
        }
        endCard(cv, t: t, start: 9.6, de: de)
    }
}

// MARK: - More helpers for videos 4–7

func monoText(_ cv: Canvas, _ s: String, _ box: CGRect, size: CGFloat, color: UInt32, alpha: CGFloat = 1) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = cv.ns
    let f = NSFont(name: "Menlo-Bold", size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
    let p = NSMutableParagraphStyle(); p.lineBreakMode = .byCharWrapping; p.lineHeightMultiple = 1.15
    NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: NSColor(cgColor: rgb(color, alpha))!, .paragraphStyle: p])
        .draw(with: box, options: [.usesLineFragmentOrigin])
    NSGraphicsContext.restoreGraphicsState()
}

/// Terminal window that types the install command, then prints the result.
func drawTerminal(_ cv: Canvas, _ r: CGRect, typed: CGFloat, done: CGFloat, de: Bool) {
    let c = cv.c
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: 10), blur: 30, color: rgb(0x000000, 0.5))
    c.addPath(rr(r, 18)); c.setFillColor(rgb(0x101219, 0.97)); c.fillPath()
    c.restoreGState()
    for i in 0..<3 {
        c.addEllipse(in: CGRect(x: r.minX + 20 + CGFloat(i) * 22, y: r.minY + 16, width: 13, height: 13))
        c.setFillColor(rgb(0x3A3D4D)); c.fillPath()
    }
    let cmd = "curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/install.sh | bash"
    let n = Int(CGFloat(cmd.count) * clamp(typed))
    let caret = typed < 1 && Int(CACurrentMediaTime() * 0) == 0 ? "▍" : ""
    let fs = r.width * 0.042
    monoText(cv, "$ " + String(cmd.prefix(n)) + caret, CGRect(x: r.minX + 26, y: r.minY + 50, width: r.width - 52, height: r.height),
             size: fs, color: 0xE8ECFF)
    if done > 0 {
        let lines = de
            ? ["DockTwin wird geladen …", "Installiert: /Applications/DockTwin.app", "Fertig ✓"]
            : ["Downloading DockTwin …", "Installed to /Applications/DockTwin.app", "Done ✓"]
        for (i, l) in lines.enumerated() {
            let a = clamp(done * 3 - CGFloat(i))
            if a <= 0 { continue }
            monoText(cv, l, CGRect(x: r.minX + 26, y: r.minY + 50 + fs * 4.4 + CGFloat(i) * fs * 1.5, width: r.width - 52, height: fs * 2),
                     size: fs, color: i == 2 ? 0x3FE0AE : 0x9AA3C7, alpha: a)
        }
    }
}

/// Context menu above a dock tile (opened by press and hold).
func drawMenu(_ cv: Canvas, above tile: CGRect, items: [String], p: CGFloat) {
    guard p > 0.01 else { return }
    let c = cv.c
    let fs = tile.width * 0.34
    let widest = items.map { ($0 as NSString).size(withAttributes: [.font: font(fs, "Medium")]).width }.max() ?? 0
    let w = widest + fs * 2.2, rowH = fs * 1.6       // wide enough for the longest item: no wrapping
    let h = rowH * CGFloat(items.count) + fs * 0.8
    let r = CGRect(x: tile.midX - w / 2, y: tile.minY - h - fs * 0.6 + (1 - easeOut(p)) * 20, width: w, height: h)
    c.saveGState()
    c.setAlpha(easeOut(p))
    c.setShadow(offset: CGSize(width: 0, height: 8), blur: 24, color: rgb(0x000000, 0.45))
    c.addPath(rr(r, fs * 0.6)); c.setFillColor(rgb(0x262838, 0.94)); c.fillPath()
    c.restoreGState()
    c.addPath(rr(r, fs * 0.6)); c.setStrokeColor(rgb(0xFFFFFF, 0.18 * easeOut(p))); c.setLineWidth(1.5); c.strokePath()
    for (i, it) in items.enumerated() {
        text(cv, it, CGRect(x: r.minX + fs * 0.8, y: r.minY + fs * 0.45 + CGFloat(i) * rowH, width: w - fs * 1.6, height: rowH),
             size: fs, weight: "Medium", alpha: easeOut(p), align: .left)
    }
}

// MARK: - 4) The carousel as a video (12 s)

for de in [false, true] {
    render("video4-why-docktwin-\(de ? "de" : "en").mp4", seconds: 12) { cv, t in
        drawStage(cv, glow: 0x3D63FF, glow2: 0x7A3CF0)
        var st = SetupState(); st.dockScale = 1.3
        let seg = min(3, Int(t / 2.4)), local = t - CGFloat(seg) * 2.4
        switch seg {
        case 0: st.hoverMon = 0.3 + 0.4 * easeInOut(phase(local, 0.2, 2.2))
        case 1: st.twin = 0; st.cursorMon = CGPoint(x: 0.5 + sin(local * 6) * 0.1, y: 0.93)
        case 2: st.twin = phase(local, 0.3, 1.0); st.hoverMon = local > 1.2 ? 0.4 : nil; st.magAmount = easeOut(phase(local, 1.2, 1.6))
        default: st.hoverMon = 0.7; st.dark = false
        }
        drawSetup(cv, sceneArea, st, vertical: true)
        let kick = de ? ["MAC-TIPP", "DAS PROBLEM", "DIE LÖSUNG", "DARUM LIEBST DU ES"] : ["MAC TIP", "THE PROBLEM", "THE FIX", "WHY YOU'LL LOVE IT"]
        let titles = de
            ? ["Dein Dock.\nAuf beiden Bildschirmen.", "macOS zeigt das Dock nur auf einem Bildschirm.", "DockTwin spiegelt es. Live.",
               "Vergrößerung · Vollbild · Hell & Dunkel · Touch"]
            : ["Your Dock.\nOn both screens.", "macOS shows the Dock on one screen only.", "DockTwin mirrors it. Live.",
               "Magnify · Full screen · Light & dark · Touch"]
        let his: [(String, UInt32)] = de ? [("beiden", 0x8FB6FF), ("einem", 0xFF7A6B), ("Live.", 0x8FB6FF), ("Touch", 0x8FB6FF)]
                                         : [("both", 0x8FB6FF), ("one", 0xFF7A6B), ("Live.", 0x8FB6FF), ("Touch", 0x8FB6FF)]
        if t < 9.6 {
            animText(cv, kick[seg], CGRect(x: 60, y: 210, width: 960, height: 60), size: 40, t: local, a: 0, b: 2.4,
                     weight: "DemiBold", color: 0x8FB6FF)
            animText(cv, titles[seg], CGRect(x: 60, y: 280, width: 960, height: 380), size: seg == 3 ? 76 : 92, t: local, a: 0.05, b: 2.4,
                     hi: his[seg])
        }
        endCard(cv, t: t, start: 9.6, de: de)
    }
}

// MARK: - 5) Installed in seconds (11 s)

for de in [false, true] {
    render("video5-install-\(de ? "de" : "en").mp4", seconds: 11) { cv, t in
        drawStage(cv, glow: 0x16B8C9, glow2: 0x3D63FF)
        var st = SetupState(); st.dockScale = 1.3; st.showWindows = false
        st.twin = phase(t, 5.6, 6.4)
        st.hoverMon = t > 6.6 ? lerp(0.15, 0.85, easeInOut(phase(t, 6.6, 8.2))) : nil
        st.magAmount = easeOut(phase(t, 6.6, 7.0))
        let res = drawSetup(cv, sceneArea, st, vertical: true)
        let m = res.monScreen
        cv.c.saveGState(); cv.c.addRect(m); cv.c.clip()
        let termAlpha = 1 - phase(t, 5.4, 5.8)
        if termAlpha > 0 {
            cv.c.setAlpha(termAlpha)
            drawTerminal(cv, CGRect(x: m.minX + m.width * 0.06, y: m.minY + m.height * 0.1, width: m.width * 0.88, height: m.height * 0.62),
                         typed: phase(t, 0.6, 3.4), done: phase(t, 3.6, 5.0), de: de)
        }
        cv.c.restoreGState()
        let box = CGRect(x: 60, y: 220, width: 960, height: 420)
        animText(cv, de ? "In 10 Sekunden\ninstalliert." : "Installed in\n10 seconds.", box, size: 100, t: t, a: 0.1, b: 5.5,
                 hi: (de ? "10 Sekunden" : "10 seconds.", 0x8FB6FF))
        animText(cv, de ? "Eine Zeile.\nZwei Docks." : "One line.\nTwo Docks.", box, size: 110, t: t, a: 5.6, b: 8.6,
                 hi: (de ? "Zwei Docks." : "Two Docks.", 0x8FB6FF))
        endCard(cv, t: t, start: 8.6, de: de)
    }
}

// MARK: - 6) Before / after (10 s)

for de in [false, true] {
    render("video6-before-after-\(de ? "de" : "en").mp4", seconds: 10) { cv, t in
        let after = t >= 3.4
        drawStage(cv, glow: after ? 0x3D63FF : 0x5A2A3A, glow2: after ? 0x7A3CF0 : 0x2A1A30)
        var st = SetupState(); st.dockScale = 1.3
        if after {
            st.twin = phase(t, 3.6, 4.3)
            st.hoverMon = t > 4.6 && t < 7.2 ? lerp(0.1, 0.9, easeInOut(phase(t, 4.6, 7.0))) : nil
            st.magAmount = easeOut(phase(t, 4.6, 5.0))
        } else {
            st.twin = 0
            st.cursorMon = CGPoint(x: 0.5 + sin(t * 6) * 0.12, y: 0.93)
        }
        drawSetup(cv, sceneArea, st, vertical: true)
        if t > 3.25 && t < 3.6 {                                       // swipe flash
            cv.c.setFillColor(rgb(0xFFFFFF, 0.35 * (1 - abs(t - 3.42) / 0.18)))
            cv.c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        }
        let box = CGRect(x: 60, y: 230, width: 960, height: 400)
        animText(cv, de ? "VORHER" : "BEFORE", box, size: 140, t: t, a: 0.1, b: 3.3, color: 0xFF7A6B)
        animText(cv, de ? "kein Dock auf dem Monitor" : "no Dock on the monitor", box.offsetBy(dx: 0, dy: 170), size: 60, t: t, a: 0.4, b: 3.3,
                 weight: "DemiBold", color: 0xFFFFFF)
        animText(cv, de ? "NACHHER" : "AFTER", box, size: 140, t: t, a: 3.45, b: 7.4, color: 0x8FB6FF)
        animText(cv, de ? "mit DockTwin" : "with DockTwin", box.offsetBy(dx: 0, dy: 170), size: 60, t: t, a: 3.7, b: 7.4,
                 weight: "DemiBold", color: 0xFFFFFF)
        endCard(cv, t: t, start: 7.4, de: de)
    }
}

// MARK: - 7) Touch monitor (11 s)

for de in [false, true] {
    render("video7-touch-\(de ? "de" : "en").mp4", seconds: 11) { cv, t in
        drawStage(cv, glow: 0x7A3CF0, glow2: 0x16B8C9)
        var st = SetupState(); st.dockScale = 1.45; st.showLaptop = false
        let tapIdx = 1, holdIdx = 4
        // tap: bounce
        if t > 1.2 && t < 1.7 { st.touchMon = (CGPoint(x: 0.5 + (CGFloat(tapIdx) - 3.5) * 0.0725, y: 0.9), phase(t, 1.2, 1.7)) }
        let b = phase(t, 1.3, 2.5)
        st.bounce = [tapIdx: t > 1.3 && t < 2.5 ? abs(sin(b * .pi * 2)) * (1 - b) : 0]
        // hold: menu
        let holding = t > 3.6 && t < 6.6
        if holding { st.touchMon = (CGPoint(x: 0.5 + (CGFloat(holdIdx) - 3.5) * 0.0725, y: 0.9), min(0.6, phase(t, 3.6, 4.4))) }
        st.hoverMon = t > 3.4 && t < 6.8 ? (CGFloat(holdIdx) + 0.5) / CGFloat(st.tiles.count) : nil
        st.magAmount = easeOut(phase(t, 3.4, 3.8)) * (1 - phase(t, 6.4, 6.8))
        let area = CGRect(x: 60, y: 820, width: 960, height: 700)
        let res = drawSetup(cv, area, st, vertical: true)
        if res.monDock.count > holdIdx {
            let menuP = phase(t, 4.2, 4.5) * (1 - phase(t, 6.3, 6.6))
            cv.c.saveGState(); cv.c.addRect(res.monScreen.insetBy(dx: 0, dy: -400)); cv.c.clip()
            drawMenu(cv, above: res.monDock[holdIdx], items: de ? ["Neues Fenster", "Im Finder zeigen", "Ausblenden", "Beenden"]
                                                             : ["New Window", "Show in Finder", "Hide", "Quit"], p: menuP)
            cv.c.restoreGState()
        }
        let box = CGRect(x: 60, y: 230, width: 960, height: 420)
        animText(cv, de ? "Tippen." : "Tap.", box, size: 130, t: t, a: 0.3, b: 3.4)
        animText(cv, de ? "Halten." : "Hold.", box, size: 130, t: t, a: 3.5, b: 6.6, color: 0x8FB6FF)
        animText(cv, de ? "Perfekt für\nTouch-Monitore." : "Made for\ntouch monitors.", box, size: 100, t: t, a: 6.7, b: 8.6)
        endCard(cv, t: t, start: 8.6, de: de)
    }
}
print("videos done")
