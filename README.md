<p align="center">
  <a href="https://docktwin356.github.io/DockTwin/"><img src="docs/img/social-preview.png" width="100%" alt="Dock Twin 356. Your Mac’s Dock on every display. A MacBook and an external monitor showing the same Dock."></a>
</p>

<h1 align="center">Dock Twin 356: a second Dock for your Mac</h1>

<p align="center">
  <a href="https://github.com/docktwin356/DockTwin/releases/latest/download/DockTwin.zip"><b>Download free for Mac</b></a> ·
  <a href="https://docktwin356.github.io/DockTwin/">Try the demo</a> ·
  <a href="https://docktwin356.github.io/DockTwin/install.html">Installation</a> ·
  <a href="https://docktwin356.github.io/DockTwin/videos.html">Videos</a> ·
  <a href="https://docktwin356.github.io/DockTwin/de/" lang="de">Deutsch</a>
</p>

<p align="center">
  <a href="https://github.com/docktwin356/DockTwin/releases/latest"><img alt="Download" src="https://img.shields.io/github/v/release/docktwin356/DockTwin?label=download&color=a9baff"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-22243d">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-393a58">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-675999"></a>
  <a href="https://github.com/docktwin356/DockTwin/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/docktwin356/DockTwin/total?color=f5becd"></a>
</p>

Your pointer is on the big screen, but the Dock is on your MacBook. **DockTwin** keeps a live copy on your second display so you can open apps and switch windows right there. macOS itself shows only one Dock, see [how to get a second Dock on a Mac](https://docktwin356.github.io/DockTwin/second-dock-on-mac.html).

Move an app in your Mac’s Dock and it moves on both screens. Badges, running indicators and minimized windows follow along. On a touch monitor, tap to open an app or hold for its menu.

<p align="center">
  <img src="assets/docktwin-recording.webp" width="720" alt="Recording of DockTwin: the pointer opens Notes, moves along the Dock and quits Notes from the menu">
</p>

[Ask a question or share your monitor setup](https://github.com/docktwin356/DockTwin/discussions)

## Features

- **Mirrors your real Dock**: apps, folders, files, separators, running indicators, red badges, minimized windows, trash (empty/full).
- **Looks like the real thing**: Liquid Glass on macOS 26 and later, measured against the real Dock in light *and* dark mode. Frosted glass on macOS 14 and 15.
- **Behaves like the real thing**: magnification, name labels, bouncing app launches, right-click menus with window lists, drag files onto apps or the trash, drag an icon out to remove it from the Dock, right-click to keep an app in the Dock or empty the Trash.
- **Follows your Dock settings**: size, magnification, auto-hide, indicators, hidden apps, light/dark/auto.
- **Gets out of the way**: hides when an app is full screen on that display; move the pointer to the dock's edge to bring it back.
- **Keeps the Dock in place**: pushing the pointer to the bottom of that display no longer pulls the real Dock over (optional).
- **Keeps windows clear**: windows on that display stop above the dock, just like the real one (optional).
- **Touch friendly**: works great on touch monitors; tap to open, long press for the menu.
- **Light**: native Swift, no Electron, under 1% CPU when idle.
- **Private**: no network access, no analytics, no account.

## Install

**One line** (Terminal):

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/install.sh | bash
```

**Or with Homebrew**:

```bash
brew trust --cask docktwin356/tap/docktwin
brew install --cask docktwin356/tap/docktwin
```

**Or by hand**: download `DockTwin.zip` from the [latest release](https://github.com/docktwin356/DockTwin/releases/latest), unzip it and drag **DockTwin** to *Applications*.
DockTwin is free and not notarized by Apple, so the first time macOS may say it can't check it. Open *System Settings → Privacy & Security*, scroll down and click **Open Anyway**.

Then:

1. A DockTwin icon appears in your menu bar.
2. Click **Allow Access…** and switch DockTwin on under *Privacy & Security → Accessibility*. This lets DockTwin read your real Dock exactly and pass clicks to it. Without it DockTwin still works, but reads the Dock's settings file instead (no badges, no minimized windows).
3. Connect a second display. That's it.

> After an update macOS may ask for Accessibility access again. Switch DockTwin off and on in the list.

### Daily updates (optional)

DockTwin does not update itself. If you installed it with Homebrew, this looks for a new version every day at 12:00 and installs it:

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/scripts/homebrew-updates.sh | bash -s enable
```

Use `disable` instead of `enable` to turn it off. Homebrew may quit DockTwin while updating; open it again if the dock is missing.

### Verify your download

For manual downloads, compare the SHA-256 with the matching release asset before installing. See [download verification](RELEASES.md#verify-a-download).

[Security policy](SECURITY.md) · [Release checklist](RELEASES.md)

## Using it

The menu bar icon lets you:

| Menu item | What it does |
|---|---|
| Hide Docks | Hides or shows all copies. Shortcut: ⌃⌥⌘D. |
| Show on all extra displays | One dock on every display except the one with your real Dock. |
| Show when a display connects | Brings hidden docks back when you plug in a display. |
| Size and position | Per display: bottom, left or right edge, and the icon size. |
| Show Dock On | Pick the display. *Automatic* = first display without the menu bar. |
| Keep Windows Clear of the Dock | Moves zoomed, tiled and new windows on that display up so they don't sit under the dock. Windows you drag there yourself stay put. |
| Keep the Real Dock on Its Display | Stops the pointer just above the bottom edge of that display, so macOS doesn't move the Dock over. On by default, needs Accessibility access. |
| Open at Login | Starts DockTwin when you log in. |
| Hide Menu Bar Icon | Hides the icon. Open DockTwin again to get it back. |
| Check for Updates… | Opens the latest release. |

Clicks behave like the real Dock: click to open or switch, ⌘-click to show in Finder, ⌥-click to hide others, right-click or long press for the menu.

### Fine-tuning (optional)

```bash
defaults write io.github.docktwin356 glassStyle clear        # clearer glass (default: regular)
defaults write io.github.docktwin356 glassTint 0.4           # dark mode tint, 0 = none
defaults write io.github.docktwin356 glassTintLight 0.35     # light mode tint
defaults delete io.github.docktwin356                        # back to defaults
```

## FAQ

**How do I show the Dock on both monitors on a Mac?** macOS only shows the Dock on one display at a time; it jumps to whichever screen you push the pointer down on. DockTwin keeps a live copy on your second monitor, so you have a Dock on both screens at once. Since 1.3.0 it also keeps the real Dock from jumping.

**Is it a real second Dock?** It's a twin of your Dock, not a separate one. That's the point: you set things up once, in the real Dock.

**Does it work with three or more displays?** Yes. Pick one display in the menu, or turn on *Show on all extra displays*. The first dock at a bottom edge has everything. Further docks, and docks on the left or right edge, are simpler: menus, badges, running dots and file drops work, but there is no magnification and windows are not kept clear of them.

**Why does it need Accessibility access?** To read the real Dock's items (badges, running state, minimized windows), to pass your clicks to it, to move windows out of the dock area, and to stop the pointer just above the bottom edge so the Dock doesn't jump. DockTwin never reads window contents or keystrokes and has no network code.

**Does it slow my Mac down?** No. It sleeps when nothing changes and wakes for animations only.

**How do I uninstall it?**

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/uninstall.sh | bash
```

## Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`) and a macOS 26 SDK.

```bash
git clone https://github.com/docktwin356/DockTwin.git
cd DockTwin
./scripts/build.sh          # -> build/DockTwin.app and build/DockTwin.zip
open build/DockTwin.app
```

The build also creates `build/DockTwin.zip.sha256`. GitHub Actions checks the universal bundle and archive; see the [release checklist](RELEASES.md) for testing and notarization.

Everything is in one file: [`Sources/DockTwin.swift`](Sources/DockTwin.swift). Pull requests welcome.

## Roadmap

- Homebrew cask in the main Homebrew repository (`brew install --cask docktwin`)
- Signed and notarized builds

If DockTwin is useful to you, a ⭐ on GitHub helps other people find it.

---

## Deutsch: zweites Dock am Mac

**DockTwin** (Dock Twin 356) zeigt dein Mac-Dock zusätzlich auf deinem zweiten Bildschirm, damit du ein Dock auf beiden Monitoren hast. Mehr dazu: [Zweites Dock am Mac](https://docktwin356.github.io/DockTwin/de/zweites-dock-am-mac.html). Es ist eine Live-Kopie: gleiche Apps, gleiche Reihenfolge, gleiche Punkte und Kennzeichen, gleiche Einstellungen, gleiches Glas. Kostenlos, Open Source, für macOS 14 und neuer (Apple Silicon und Intel).

**Installieren:** Im Terminal

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/install.sh | bash
```

oder mit Homebrew:

```bash
brew trust --cask docktwin356/tap/docktwin
brew install --cask docktwin356/tap/docktwin
```

oder `DockTwin.zip` aus dem [neuesten Release](https://github.com/docktwin356/DockTwin/releases/latest) laden, entpacken und in *Programme* ziehen. Beim ersten Öffnen ggf. unter *Systemeinstellungen → Datenschutz & Sicherheit* auf **Trotzdem öffnen** klicken.

Die SHA-256-Prüfsumme des Downloads kannst du vor der Installation wie in der [Download-Verifizierung](RELEASES.md#verify-a-download) beschrieben prüfen.

Danach DockTwin unter *Datenschutz & Sicherheit → Bedienungshilfen* einschalten. Damit wird das Dock exakt kopiert und Klicks verhalten sich wie im echten Dock. Über das Symbol in der Menüleiste wählst du den Bildschirm (oder alle weiteren), den Rand und die Größe und schaltest „Beim Anmelden öffnen“ ein. DockTwin übernimmt die Sprache deines Macs (Deutsch oder Englisch).

---

MIT License. DockTwin is not affiliated with Apple. macOS and Dock are trademarks of Apple Inc. The app icons and the wallpaper shown in the pictures belong to Apple and are not covered by the MIT License.
