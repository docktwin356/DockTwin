// Renders the still images: README hero, GitHub social preview, Instagram carousel (EN + DE), TikTok cover.
// Build & run: marketing/render.sh
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "out")
let assets = URL(fileURLWithPath: CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "../assets")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

// MARK: README hero (1800 × 940)
do {
    let cv = Canvas(1800, 940)
    drawStage(cv)
    var st = SetupState()
    st.hoverMon = 0.62
    st.labels = ("Your Dock", "DockTwin – the same Dock, on your second display")
    drawSetup(cv, CGRect(x: 120, y: 90, width: 1560, height: 700), st)
    cv.png(assets.appendingPathComponent("hero.png"))
}

// MARK: GitHub social preview (1280 × 640)
do {
    let cv = Canvas(1280, 640)
    drawStage(cv)
    drawLogo(cv.c, CGRect(x: 80, y: 150, width: 150, height: 150))
    text(cv, "DockTwin", CGRect(x: 80, y: 320, width: 520, height: 90), size: 76, align: .left)
    text(cv, "Your Mac's Dock on your\nsecond display.\nFree & open source.", CGRect(x: 82, y: 420, width: 520, height: 120),
         size: 30, weight: "Medium", alpha: 0.78, align: .left, lineHeight: 1.15)
    var st = SetupState(); st.hoverMon = 0.35; st.showWindows = true
    drawSetup(cv, CGRect(x: 600, y: 150, width: 620, height: 330), st)
    cv.png(assets.appendingPathComponent("social-preview.png"))
}

// MARK: Instagram carousel (1080 × 1350)
struct Slide { var kicker: String; var title: String; var body: String; var hi: String? }
let slides: [String: [Slide]] = [
    "en": [
        Slide(kicker: "MAC TIP", title: "Your Dock.\nOn both screens.", body: "", hi: "both"),
        Slide(kicker: "THE PROBLEM", title: "macOS shows the Dock on one screen only.",
              body: "Second monitor? Reach all the way back to the laptop. Every. Single. Time.", hi: "one"),
        Slide(kicker: "THE FIX", title: "DockTwin mirrors it. Live.",
              body: "Same apps, same order, same badges, same glass. Change your Dock – the twin follows in a second.", hi: "Live."),
        Slide(kicker: "WHY YOU'LL LIKE IT", title: "Feels like the real Dock.",
              body: "✦ Magnification & labels\n✦ Hides in full screen\n✦ Light & dark mode\n✦ Touch-screen friendly\n✦ No account, no tracking", hi: "real"),
        Slide(kicker: "FREE · OPEN SOURCE", title: "Get DockTwin", body: "github.com/docktwin356/DockTwin\nLink in bio", hi: nil),
    ],
    "de": [
        Slide(kicker: "MAC-TIPP", title: "Dein Dock.\nAuf beiden Bildschirmen.", body: "", hi: "beiden"),
        Slide(kicker: "DAS PROBLEM", title: "macOS zeigt das Dock nur auf einem Bildschirm.",
              body: "Zweiter Monitor? Dann jedes Mal zurück zum Laptop. Jedes. Einzelne. Mal.", hi: "einem"),
        Slide(kicker: "DIE LÖSUNG", title: "DockTwin spiegelt es. Live.",
              body: "Gleiche Apps, gleiche Reihenfolge, gleiche Kennzeichen, gleiches Glas. Änderst du dein Dock, zieht der Zwilling sofort nach.", hi: "Live."),
        Slide(kicker: "DARUM LIEBST DU ES", title: "Fühlt sich an wie das echte Dock.",
              body: "✦ Vergrößerung & Namen\n✦ Verschwindet im Vollbild\n✦ Hell & Dunkel\n✦ Perfekt für Touch-Monitore\n✦ Kein Konto, kein Tracking", hi: "echte"),
        Slide(kicker: "KOSTENLOS · OPEN SOURCE", title: "Hol dir DockTwin", body: "github.com/docktwin356/DockTwin\nLink in der Bio", hi: nil),
    ],
]

for (lang, list) in slides {
    for (i, s) in list.enumerated() {
        let cv = Canvas(1080, 1350)
        drawStage(cv, glow: i % 2 == 0 ? 0x3D63FF : 0x7A3CF0, glow2: i % 2 == 0 ? 0x7A3CF0 : 0x16B8C9)
        let c = cv.c
        // page dots
        for j in 0..<list.count {
            let d: CGFloat = j == i ? 12 : 9
            c.addEllipse(in: CGRect(x: 540 - CGFloat(list.count) * 14 + CGFloat(j) * 28 - d / 2 + 7, y: 1290 - d / 2, width: d, height: d))
            c.setFillColor(rgb(0xFFFFFF, j == i ? 0.9 : 0.3)); c.fillPath()
        }
        if i == list.count - 1 {
            drawLogo(c, CGRect(x: 390, y: 250, width: 300, height: 300))
            text(cv, s.kicker, CGRect(x: 80, y: 620, width: 920, height: 50), size: 30, weight: "DemiBold", color: 0x8FB6FF)
            text(cv, s.title, CGRect(x: 80, y: 670, width: 920, height: 160), size: 92)
            text(cv, s.body, CGRect(x: 80, y: 820, width: 920, height: 160), size: 40, weight: "Medium", alpha: 0.8, lineHeight: 1.25)
            pill(cv, lang == "de" ? "Kostenlos laden" : "Download free", center: CGPoint(x: 540, y: 1040), size: 38, bg: 0x3D63FF)
            cv.png(out.appendingPathComponent("instagram-\(lang)-\(i + 1).png"))
            continue
        }
        text(cv, s.kicker, CGRect(x: 80, y: 110, width: 920, height: 50), size: 30, weight: "DemiBold", color: 0x8FB6FF)
        let th = text(cv, s.title, CGRect(x: 80, y: 160, width: 920, height: 400), size: i == 0 ? 104 : 76,
                      highlight: s.hi.map { ($0, 0x8FB6FF) })
        var bh: CGFloat = 0
        if !s.body.isEmpty {
            bh = text(cv, s.body, CGRect(x: 100, y: 190 + th, width: 880, height: 400), size: i == 3 ? 40 : 38, weight: "Medium",
                 alpha: 0.8, align: i == 3 ? .left : .center, lineHeight: 1.3)
        }
        var st = SetupState()
        switch i {
        case 0: st.hoverMon = 0.55
        case 1: st.twin = 0; st.cursorMon = CGPoint(x: 0.5, y: 0.93)
        case 2: st.hoverMon = 0.4
        default: st.hoverMon = 0.7; st.dark = i == 3 ? false : true
        }
        let top: CGFloat = max(i == 0 ? 640 : 700, 190 + th + bh + 70)   // never under the text
        drawSetup(cv, CGRect(x: 50, y: top, width: 980, height: 560), st)
        if i == 0 {
            pill(cv, lang == "de" ? "Kostenlose Mac-App  →" : "Free Mac app  →", center: CGPoint(x: 540, y: 1180), size: 36, bg: 0x3D63FF)
        }
        cv.png(out.appendingPathComponent("instagram-\(lang)-\(i + 1).png"))
    }
}

// MARK: TikTok / Reels cover (1080 × 1920)
for lang in ["en", "de"] {
    let cv = Canvas(1080, 1920)
    drawStage(cv)
    text(cv, lang == "de" ? "Dein Mac-Dock\nauf BEIDEN\nBildschirmen" : "Your Mac Dock\non BOTH\nscreens",
         CGRect(x: 60, y: 150, width: 960, height: 500), size: lang == "de" ? 104 : 112, highlight: (lang == "de" ? "BEIDEN" : "BOTH", 0x8FB6FF))
    var st = SetupState(); st.hoverMon = 0.5
    drawSetup(cv, CGRect(x: 90, y: 640, width: 900, height: 900), st, vertical: true)
    pill(cv, lang == "de" ? "kostenlos · open source" : "free · open source", center: CGPoint(x: 540, y: 1790), size: 40, bg: 0x3D63FF)
    cv.png(out.appendingPathComponent("cover-\(lang).png"))
}
print("images done")
