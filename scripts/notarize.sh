#!/bin/bash
# Prepare a signed, stapled and verified ZIP on a maintainer's Mac.
# Requires a Developer ID Application certificate and a notarytool keychain profile.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${DOCKTWIN_SIGN_IDENTITY:?Set to your Developer ID Application identity}"
: "${DOCKTWIN_NOTARY_PROFILE:?Set to your notarytool keychain profile name}"
case "$DOCKTWIN_SIGN_IDENTITY" in
  "Developer ID Application: "*) ;;
  *) echo "Use a Developer ID Application certificate, not an ad-hoc or development certificate." >&2; exit 1 ;;
esac
xcrun notarytool --version
security find-identity -v -p codesigning

./scripts/build.sh
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
APP="$TMP/DockTwin.app"
ditto build/DockTwin.app "$APP"
codesign --force --options runtime --timestamp --sign "$DOCKTWIN_SIGN_IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

# The submitted archive and the final distribution archive are distinct.
ditto -c -k --keepParent "$APP" "$TMP/submission.zip"
xcrun notarytool submit "$TMP/submission.zip" --keychain-profile "$DOCKTWIN_NOTARY_PROFILE" \
  --wait --output-format json > "$TMP/result.json"
cat "$TMP/result.json"
STATUS="$(plutil -extract status raw -o - "$TMP/result.json")"
if [ "$STATUS" != Accepted ]; then
  echo "Notarization was not accepted. Inspect the submission log before retrying." >&2
  exit 1
fi
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
spctl --assess --type execute --verbose=2 "$APP"

ditto -c -k --norsrc --noextattr --keepParent "$APP" "$TMP/DockTwin.zip"
( cd "$TMP" && shasum -a 256 DockTwin.zip > DockTwin.zip.sha256 )
VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist")"
OUT="build/notarized/$VERSION"
mkdir -p "$OUT"
mv "$TMP/DockTwin.zip" "$TMP/DockTwin.zip.sha256" "$OUT/"
echo "Notarized archive and checksum: $OUT (not uploaded)"
