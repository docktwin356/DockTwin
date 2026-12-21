# Changelog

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
