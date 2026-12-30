<p align="center"><img src="docs/img/logo-256.png" width="112" alt=""></p>
<h1 align="center">Dock Twin 356</h1>
<p align="center">Your Mac’s Dock on every display.</p>
<p align="center">
  <a href="https://github.com/docktwin356/DockTwin/releases/latest/download/DockTwin.zip"><img src="assets/download.svg" height="48" alt="Download for free"></a>
</p>
<p align="center">
  <a href="https://docktwin356.github.io/DockTwin/">Website</a> · <a href="#install">Installation</a> · <a href="#features">Features</a> · <a href="#questions">Questions</a> · <a href="README.de.md">Deutsch</a>
</p>

<a href="https://docktwin356.github.io/DockTwin/#trailer">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/img/trailer.webp">
    <img src="assets/trailer.webp" width="100%" alt="Only the MacBook has a Dock. It lifts off and splits in two. One copy lands on the external monitor, and in the end every display shows the same Dock.">
  </picture>
</a>
<p align="center"><a href="https://docktwin356.github.io/DockTwin/#trailer">Watch the trailer with sound</a> (44 seconds)</p>

<p align="center">
  <a href="https://github.com/docktwin356/DockTwin/releases/latest"><img alt="Version" src="https://img.shields.io/github/v/release/docktwin356/DockTwin?label=version&color=a9baff"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-22243d">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-393a58">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-675999"></a>
  <a href="https://github.com/docktwin356/DockTwin/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/docktwin356/DockTwin/total?color=f5becd"></a>
</p>

Your pointer is on the big screen, but the Dock is on your MacBook. macOS only ever shows one. DockTwin gives you a [second Dock on your Mac](https://docktwin356.github.io/DockTwin/second-dock-on-mac.html), right where you’re working. It’s a live copy: reorder your apps in the original and the copy follows.

<a id="install"></a>

## Installation

**Terminal**
```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/install.sh | bash
```

**Homebrew**
```bash
brew trust --cask docktwin356/tap/docktwin
brew install --cask docktwin356/tap/docktwin
```

**Manual download**

Download `DockTwin.zip` from the [latest release](https://github.com/docktwin356/DockTwin/releases/latest). Unzip it and drag **DockTwin** to *Applications*. If macOS says it can’t verify the app when you first open it, go to *System Settings → Privacy & Security* and click **Open Anyway**.

### After installation

1. Open DockTwin if it isn’t running. Click **Allow Access…** in the welcome window or **Allow Accessibility Access…** from the DockTwin menu in the menu bar.
2. Turn on DockTwin under *System Settings → Privacy & Security → Accessibility*.
3. Connect a second display. To choose a different screen, click the DockTwin icon in the menu bar and select **Show Dock On**.

If macOS asks again after an update, switch DockTwin off and back on in the Accessibility list.

## Features

<img src="assets/magnification.webp" width="100%" alt="The copied Dock on a monitor, up close. The icons grow under the pointer, Mail has a red badge, and a dot marks the running Finder.">

- **Live copy.** See your apps and folders alongside files and separators. Running dots, badges and minimized windows follow the original Dock. The Trash icon shows when it’s full.
- **Appearance.** DockTwin follows your Dock’s size and magnification settings. It also respects your preferences for running indicators and hidden apps. It matches light and dark mode automatically, with Liquid Glass on macOS 26 or later and frosted glass on macOS 14 and 15.
- **Mouse and touch.** Click or tap to open an app. Folders unfold as a list. Right-click or press and hold for an app’s window list and menu. Icons show names on hover and bounce at launch.
- **Drag and drop.** Drop files on apps or the Trash. Drag an icon out to remove it from the Dock. Use the context menu to keep an app in the Dock or empty the Trash.
- **Windows where you work.** An app you start from a copy opens on that display. If it already has windows on several displays, a click brings forward the one where you clicked. Right-click an app to see where its windows are and bring one over.
- **Screen space.** DockTwin respects auto-hide and hides during full-screen use on that display. Move the pointer to the edge to bring it back. You can keep windows above the copy and prevent the original Dock from switching screens.

DockTwin is free and open source. It’s written in Swift and uses your Mac’s language for its menus (English or German). It has no analytics and requires no account. It stays offline unless you turn on **Tell Me About New Versions**. Then it asks GitHub once a day for the latest version number.

## Limitations

Only the first copy along a bottom edge supports magnification and keeps windows clear. Additional copies and side Docks still support menus and file drops, and show badges and running dots.

Apple hasn’t notarized DockTwin. The app doesn’t update itself.

## Reference

<details>
<summary>Menu bar settings and shortcuts</summary>

| Menu item | What it does |
|---|---|
| Hide Docks / Show Docks | Toggle all copies with ⌃⌥⌘D. |
| Show on all extra displays | Show a copy on every display except the one with the original Dock. |
| Show when a display connects | Restore hidden copies when you connect a display. |
| Size and position | Choose icon size and the bottom, left or right edge for each display. |
| Show Dock On | Choose a display. Automatic prefers the first available display without the menu bar. |
| Keep Windows Clear of the Dock | Move new, zoomed or tiled windows above the Dock. Windows you drag there yourself stay put. |
| Windows Where You Click | Open apps you start from a copy on that display. When an app has windows on several displays, a click brings forward only the window on the display you clicked. Background windows on other displays stay behind your work. Open windows stay where they are. On by default. Requires Accessibility access. |
| Keep the Real Dock on Its Display | Stop the pointer just above the bottom edge so the original Dock stays put. On by default. Requires Accessibility access. |
| Window Previews with DockDoor | Rest the pointer on a running app and [DockDoor](https://dockdoor.net) 1.31 or later shows its windows. Off by default and only listed if you have DockDoor. macOS asks once if DockTwin may control it. Works for Docks at the bottom edge. |
| Open at Login | Start DockTwin when you log in. |
| Hide Menu Bar Icon | Hide the icon. Open DockTwin again to restore it. |
| Check for Updates… | Open the latest release on GitHub. |
| Tell Me About New Versions | Ask GitHub once a day. A dot next to the menu bar icon and a line in the menu tell you when there’s a new version. Off by default. |

Click an app to open or switch to it. ⌘-click reveals it in Finder. ⌥-click hides the currently active app. ⌥⌘-click hides the other apps.

If an app has windows on another display, its menu says where each one is. **Bring Here** moves one window or all of them. Full-screen windows and windows on other desktops stay where they are.

A plain click on an app in the real Dock does the same: only the window on the display with the Dock comes forward. For this DockTwin sees nothing but left clicks that macOS delivers to the Dock. Dragging, long presses and clicks with a modifier key are left to the Dock.

A click works like the real Dock always did if the app is hidden, a modal dialog needs your attention, or the app has no open window on this display. The same applies if macOS cannot activate a specific window.

</details>

<details>
<summary>Adjust the glass effect</summary>

```bash
defaults write io.github.docktwin356 glassStyle clear        # clearer glass (default: regular)
defaults write io.github.docktwin356 glassTint 0.4           # dark mode tint, 0 = none
defaults write io.github.docktwin356 glassTintLight 0.35     # light mode tint
defaults delete io.github.docktwin356                        # back to defaults
```

The last command resets all DockTwin preferences.

</details>

<details>
<summary>Daily updates with Homebrew</summary>

If you installed DockTwin with Homebrew, this schedules a daily check at noon and installs available updates.

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/scripts/homebrew-updates.sh | bash -s enable
```

Replace `enable` with `disable` to stop daily updates. Homebrew may quit DockTwin during an update. Reopen it if the copy disappears.

</details>

<details>
<summary>Verify a download</summary>

Before installing a manual download, compare its SHA-256 checksum with the matching release asset. See [download verification](RELEASES.md#verify-a-download) and the [security policy](SECURITY.md).

</details>

<details>
<summary>Build from source</summary>

You need the Xcode Command Line Tools (`xcode-select --install`) and a macOS 26 SDK.

```bash
git clone https://github.com/docktwin356/DockTwin.git
cd DockTwin
./scripts/build.sh          # -> build/DockTwin.app and build/DockTwin.zip
open build/DockTwin.app
```

The build also creates `build/DockTwin.zip.sha256`. GitHub Actions checks the universal app and archive. The [release checklist](RELEASES.md) covers testing and notarization.

</details>

<a id="questions"></a>

## Questions

<details>
<summary>How do I show the Dock on both monitors on a Mac?</summary>

macOS can’t do it by itself. The Dock lives on one display and jumps to another when you push the pointer against the bottom edge there. DockTwin adds a copy that stays put on your second monitor. Install it, allow Accessibility access and connect the display. The [guide to a second Dock](https://docktwin356.github.io/DockTwin/second-dock-on-mac.html) shows what macOS offers and where it stops.

</details>

<details>
<summary>Can I keep different apps on each display?</summary>

Each copy mirrors the same Dock. Change the original to update every screen. For three or more displays, choose **Show on all extra displays** to see a copy on each additional screen.

</details>

<details>
<summary>Why does DockTwin need Accessibility access?</summary>

It reads Dock items and passes clicks to the original Dock. Access also lets it notice plain left clicks on apps in the original Dock, bring windows over from another display, move them clear of the copy and keep the original Dock on its display. It never reads window contents or keystrokes.

Without access, DockTwin reads the Dock preferences file. Badges and minimized windows are unavailable.

</details>

<details>
<summary>Why does macOS ask about my Downloads folder?</summary>

Because you clicked it in a copy, and DockTwin lists what’s inside. macOS asks once each for Downloads, Documents, the Desktop and external or network drives. If you say no, Finder opens the folder instead. DockTwin reads names, dates and icons, never the contents of your files.

</details>

<details>
<summary>How much CPU does it use?</summary>

DockTwin pauses animations when idle. It uses less than 1% CPU when idle.

</details>

<details>
<summary>How do I uninstall DockTwin?</summary>

This removes the app, its preferences and log, along with the optional daily update job.

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/uninstall.sh | bash
```

</details>

## Roadmap

- Get DockTwin into the main Homebrew repository, so `brew install --cask docktwin` is enough. [Homebrew asks for 75 stars](https://docs.brew.sh/Package-Acceptance-Policy) first, so yours counts.
- Sign releases with a Developer ID and submit them to Apple for notarization.

## Contributing

[Ask a question or share your display setup in Discussions](https://github.com/docktwin356/DockTwin/discussions). Pull requests are welcome. The app lives in [Sources/DockTwin.swift](Sources/DockTwin.swift).

## Deutsch

Du möchtest ein [zweites Dock am Mac](https://docktwin356.github.io/DockTwin/de/zweites-dock-am-mac.html)? DockTwin zeigt dein Dock auch auf dem externen Monitor. Die [deutsche Anleitung](README.de.md) erklärt die Installation und alle Einstellungen.

## License

[MIT License](LICENSE). DockTwin is not affiliated with Apple. macOS and Dock are trademarks of Apple Inc. The app icons and wallpaper shown in the images belong to Apple and are not covered by the MIT License.
