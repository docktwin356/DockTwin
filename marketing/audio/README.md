# Audio for the promo videos

Made with ElevenLabs on 2026-12-14 (flow "DockTwin Video-Ton"). `bin/mix` (source in `../mix/main.swift`) puts it into the videos.

| File | What |
|---|---|
| `vo-en-1…7.mp3` | English voice-over, voice "Luke - Upbeat Gaming Commentator", model eleven_v4 |
| `vo-de-1…7.mp3` | German voice-over, voice "Christian - klar, unaufgeregt und nahbar", model eleven_v4 |
| `music.mp3` | 20 s instrumental, Eleven Music v2.5 (checked: no vocals) |
| `sfx-*.mp3` | whoosh, pop, tap, typing, chime, shimmer: Eleven sound effects v3 |
| `timing.json` | written by `bin/mix --plan`: how each video is stretched so its scenes match its voice-over |

Each voice-over is one take with `[long pause]` between the lines; the mixer cuts it at the longest pauses
and starts each line on its scene. New text: generate it the same way, save it under the same name, run `../render.sh`.

Scripts (EN / DE):

1. macOS shows your Dock on just ONE screen. · Meet DockTwin. · Same apps. Same glass. Live. · Free and open source. Link in bio.
   Dein Mac zeigt das Dock nur auf EINEM Bildschirm. · Das ist DockTwin. · Gleiche Apps. Gleiches Glas. Live. · Kostenlos und Open Source. Link in der Bio.
2. POV: you got a second monitor... · and the Dock stays on the laptop. · One free app fixes it. · DockTwin. Link in bio.
   POV: Du hast einen zweiten Monitor … · und das Dock bleibt auf dem Laptop. · Eine kostenlose App löst das. · DockTwin. Link in der Bio.
3. It follows your Dock, live. · Light and dark mode. · Hides in full screen. · And it's made for touch screens. · DockTwin. Free on GitHub.
   Folgt deinem Dock, live. · Hell und dunkel. · Verschwindet im Vollbild. · Und perfekt für Touch-Monitore. · DockTwin. Kostenlos auf GitHub.
4. Mac tip: your Dock, on both screens. · macOS only shows it on one. · DockTwin mirrors it. Live. · Magnify, full screen, light and dark, touch. · Free and open source. Link in bio.
   Mac-Tipp: Dein Dock auf beiden Bildschirmen. · Dein Mac zeigt es nur auf einem. · DockTwin spiegelt es. Live. · Vergrößerung, Vollbild, Hell und Dunkel, Touch. · Kostenlos und Open Source. Link in der Bio.
5. DockTwin installs in 10 seconds. · Paste one line into Terminal... · and boom: two Docks. · Free on GitHub. Link in bio.
   DockTwin ist in 10 Sekunden installiert. · Eine Zeile ins Terminal … · und zack: zwei Docks. · Kostenlos auf GitHub. Link in der Bio.
6. Before: no Dock on my monitor. · After: DockTwin. The same Dock, on both screens. · It's free. Link in bio.
   Vorher: kein Dock auf dem Monitor. · Nachher: mit DockTwin. Dasselbe Dock auf beiden Bildschirmen. · Kostenlos. Link in der Bio.
7. Tap to open. · Hold for the menu. · Made for touch monitors. · DockTwin. Link in bio.
   Tippen zum Öffnen. · Halten fürs Menü. · Perfekt für Touch-Monitore. · DockTwin. Link in der Bio.

ElevenLabs free plan: credit ElevenLabs (e.g. "elevenlabs.io" in the post text) and no commercial use; a paid plan lifts both.
