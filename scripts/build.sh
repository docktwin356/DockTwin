#!/bin/bash
# Builds DockTwin.app (Apple silicon + Intel, macOS 14 or later) and a release zip.
#   ./scripts/build.sh            -> build/DockTwin.app and build/DockTwin.zip
# Needs the Xcode Command Line Tools (xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
VERSION="$(sed -n 's/^let appVersion *= *"\(.*\)"/\1/p' Sources/DockTwin.swift)"
BUILD="$ROOT/build"
APP="$BUILD/DockTwin.app"
MIN="14.0"

rm -rf "$APP" "$BUILD/DockTwin.zip" "$BUILD/DockTwin.zip.sha256" "$BUILD/obj"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$BUILD/obj"

for ARCH in arm64 x86_64; do
  echo "Compiling $ARCH …"
  # -O hangs the x86_64 optimizer on this file (Swift 6.x); -Osize is just as fast at runtime here.
  OPT="-O"; [ "$ARCH" = x86_64 ] && OPT="-Osize"
  swiftc "$OPT" -swift-version 5 -target "$ARCH-apple-macos$MIN" \
    -o "$BUILD/obj/DockTwin-$ARCH" Sources/DockTwin.swift \
    -framework AppKit -framework QuartzCore -framework ServiceManagement
done
lipo -create -output "$APP/Contents/MacOS/DockTwin" "$BUILD/obj/DockTwin-arm64" "$BUILD/obj/DockTwin-x86_64"

if [ -f assets/AppIcon.icns ]; then cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"; fi

# macOS shows these once: when you switch on the window previews with DockDoor, and when you click such a folder in a copy.
ASK_EN="DockTwin asks DockDoor to show its window previews above the copy of your Dock, too."
ASK_DE="DockTwin bittet DockDoor, seine Fenster-Vorschau auch über der Kopie deines Docks zu zeigen."
FOLDER_EN="DockTwin lists what is in this folder when you click it in the copy of your Dock."
FOLDER_DE="DockTwin zeigt als Liste, was in diesem Ordner liegt, wenn du ihn in der Kopie deines Docks anklickst."
FOLDER_KEYS="$(printf 'NS%sUsageDescription ' DownloadsFolder DocumentsFolder DesktopFolder RemovableVolumes NetworkVolumes)"
ask() { # language, text about DockDoor, text about folders
  mkdir -p "$APP/Contents/Resources/$1.lproj"
  { echo "\"NSAppleEventsUsageDescription\" = \"$2\";"
    for KEY in $FOLDER_KEYS; do echo "\"$KEY\" = \"$3\";"; done; } > "$APP/Contents/Resources/$1.lproj/InfoPlist.strings"
}
ask en "$ASK_EN" "$FOLDER_EN"
ask de "$ASK_DE" "$FOLDER_DE"

# CFBundleAllowMixedLocalizations: DockTwin speaks English and German, but names of files and apps come in the language of the Mac.
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>io.github.docktwin356</string>
  <key>CFBundleName</key><string>DockTwin</string>
  <key>CFBundleDisplayName</key><string>DockTwin</string>
  <key>CFBundleExecutable</key><string>DockTwin</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>de</string></array>
  <key>CFBundleAllowMixedLocalizations</key><true/>
  <key>LSMinimumSystemVersion</key><string>$MIN</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>$ASK_EN</string>
$(for KEY in $FOLDER_KEYS; do echo "  <key>$KEY</key><string>$FOLDER_EN</string>"; done)
  <key>NSHumanReadableCopyright</key><string>MIT License · github.com/docktwin356/DockTwin</string>
</dict></plist>
PL

# Ad-hoc signature (free). With an Apple Developer ID you could sign and notarize instead:
#   codesign --force --options runtime -s "Developer ID Application: …" "$APP"
codesign --force --deep -s - "$APP"
codesign --verify --verbose=1 "$APP"

( cd "$BUILD" && ditto -c -k --norsrc --noextattr --keepParent DockTwin.app DockTwin.zip )
rm -rf "$BUILD/obj"
( cd "$BUILD" && shasum -a 256 DockTwin.zip > DockTwin.zip.sha256 && cat DockTwin.zip.sha256 )
echo "Built DockTwin $VERSION -> $APP"
