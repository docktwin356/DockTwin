# DockTwin 1.4 developer preview

Build with `./scripts/build.sh`. Keep the stable release installed until you have tested your screen layout. This preview is ad-hoc signed.

In the menu bar, open **Setup assistant** to review permissions and login settings. **Show on all extra displays** mirrors the Dock on each available extended display. Under **Size and position**, pick a display, then choose bottom, left or right and an icon size. Settings follow each display UUID. Control–Option–Command–D toggles visibility if the shortcut is available. **Show when a display connects** restores hidden mirrors while DockTwin is running. Use **Open at Login** to keep it available.

The first bottom mirror has full controls. Additional or side mirrors use a compact panel with click-to-open and badges. They do not yet support magnification, window avoidance, full-screen hiding, contextual menus or dragging. Without Accessibility, the first display is treated as the real Dock's screen. Before a stable release, test three physical screens, disconnect and reconnect, sleep, mixed scaling, moving the original Dock and permission changes.

## Optional Homebrew updates

For an existing Homebrew installation, run `scripts/homebrew-updates.sh check` to see available updates. Use `scripts/homebrew-updates.sh enable` to install a per-user daily launch agent for the stable DockTwin cask. Disable it with `scripts/homebrew-updates.sh disable` before uninstalling. Homebrew may quit the app during upgrades. Direct ZIP installations remain manual.
