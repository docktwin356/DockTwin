# Changelog

## 3.2.0 – 2026-12-30

The version number jumps from 1.4.1 to 3.2. There were no public releases in between.

- Right-click menus open above the icon on bottom docks, even when an app has a long list of windows.
- Magnification is as strong as in the real Dock, with the same curve and the same speed. Before, icons on a larger display grew much less than in the real Dock next to it. A full bar now slides past the edges of the display while you move along it, as the real one does.
- Folders unfold in the copy: a click on a folder such as Downloads shows what is in it as a list next to the icon, sorted the way your Dock sorts it, with subfolders. Before, the click only opened the Finder. In the list a click opens an item and ⌘-click shows it in the Finder. For Downloads, Documents, the Desktop and external or network drives, macOS asks once whether DockTwin may look inside. If you say no, the Finder opens the folder as before.
- Bring windows over: if an app has windows on another display, its right-click menu says where each one is. *Bring Here* moves one over, or all open ones at once.
- *Windows Where You Click* opens a newly launched app on the display you clicked. If the app has windows on multiple displays, a click brings forward only the window on that display. Windows on other displays can stay behind your work. A plain click on an app in the real Dock does the same for the display the Dock is on. Existing windows and groups of restored windows keep their positions. You can turn this off in the menu.
- Window previews on the copies, too: if you use [DockDoor](https://dockdoor.net), rest the pointer on a running app and it shows the app's windows, with the same delay as on the real Dock. Turn on *Window Previews with DockDoor* in the menu; macOS asks once for permission. For docks at the bottom edge.
- *Tell Me About New Versions* (off by default): DockTwin asks GitHub once a day for the latest version number. When there is a new one, a dot appears next to the menu bar icon and a line in its menu. Without it DockTwin never goes online, as before.

## 1.4.1 – 2026-12-25

- Windows that macOS tiles or zooms down to the screen edge are always kept clear of the copy. Before, such a window could count as placed there by hand and stay below it.
- If an app is too busy to react right away, DockTwin tries again a few times. Before, its window stayed below the copy.

## 1.4.0 – 2026-12-22

- Copies on all extra displays, compact panels on the left or right edge, icon size per display, a shortcut (⌃⌥⌘D) to hide and show, a setup assistant and optional daily Homebrew updates.
- Compact panels have the same menu as the main copy, accept files on apps and the Trash, show running dots and names, and hide for full-screen apps or when the real Dock hides automatically.
- Full screen is now recognized below a MacBook's camera notch and with two apps side by side. Before, the copy stayed on top of them.
- With another display below it, a hidden copy no longer comes back while the pointer is on that lower display. Only the edge of its own display counts.
- Automatic picks a display without the menu bar whenever one is free, also with three displays. Unplugging the display with the real Dock no longer puts a copy on top of it.
- The real Dock is kept in place from every display with a copy, not just the first.
- The copy no longer jumps onto the real Dock when the Dock briefly stops responding, and an auto-hidden Dock above another display is located correctly.
- Changing resolution or arrangement moves the copy right away. Unplugging a display during a press or drag leaves nothing stuck, and windows macOS moves while displays change no longer count as moved by you. A window you placed over the dock stays there, but only at that exact spot, also after hiding it or switching Spaces.
- A window you pick from the right-click list gets the focus even if it is on another display. Before, the window you used last often got it instead.
- Files that cannot be moved to the Trash slide back instead of seeming to vanish. If only some of them fail, you hear a beep.
- Activity Monitor's CPU history icon uses the real Dock's colors in dark mode too.
- The uninstall script also removes the optional update job.
- The ZIP gives a valid app with every tool, also with `unzip` in Terminal.

## 1.3.1 – 2026-12-21

- DockTwin keeps badges and minimized windows visible when the Dock briefly stops responding. It falls back to Dock preferences after five consecutive misses or immediately if Accessibility access is lost.

## 1.3.0 – 2026-12-19

- The real Dock stays where it is: pushing the pointer to the bottom of the display with the copy no longer pulls the Dock over. Can be turned off in the menu. Needs Accessibility access.
- If the real Dock is on that display anyway, the copy moves to another display, so the two never overlap.
- The copy now has the size the real Dock would have on that display. Before, it was too small if you never changed the Dock size.
- Activity Monitor's CPU history icon uses the real Dock's colors in light mode.

## 1.2.0 – 2026-12-18

- Empty the Trash from the second display: right-click it (or press and hold) and pick Empty Trash. The Finder asks first, as usual. Needs Accessibility access.
- Keep in Dock: right-click a running or recent app to keep it in the Dock. The real Dock restarts briefly to apply the change.
- Fixed: the dock no longer disappears for a moment when macOS switches between light and dark mode.

## 1.1.0 – 2026-12-18

- Windows you move yourself now stay where you drop them, even over the dock, like with the real Dock. Only zoomed, tiled and newly opened windows are kept clear of it.
- Remove items from the Dock on the second display: drag an icon out or onto the Trash, or press and hold and pick Remove from Dock. The real Dock restarts briefly to apply the change.

## 1.0.0 – 2026-12-14

First public release.

- Live twin of the macOS Dock on a second display: apps, folders, files, separators, running dots, badges, minimized windows, trash.
- Liquid Glass on macOS 26+, measured against the real Dock in light and dark mode; frosted glass on macOS 14–15.
- Magnification, labels, launch bounce, right-click and press-and-hold menus, drag and drop onto apps and trash.
- Follows the real Dock's settings (size, magnification, auto-hide, indicators, hidden apps) and light/dark/auto.
- Hides for full-screen apps; slide to the bottom edge to reveal.
- Keeps windows on that display clear of the dock (optional).
- Menu bar icon: pick the display, open at login, hide icon, check for updates.
- English and German.
