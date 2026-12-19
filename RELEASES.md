# Release checklist

## Verify a download

Download DockTwin.zip from the official [GitHub Releases](https://github.com/docktwin356/DockTwin/releases).
Compare the SHA-256 shown for the matching release asset (not a different version)
with the result on your Mac:

```bash
cd ~/Downloads
shasum -a 256 DockTwin.zip
```

For v1.2.0 specifically, GitHub's published release asset metadata records the
following SHA-256 digest:

```text
a75c0f12eebe62ccf100e6dcf6ecacc0ac48827c93be45317f09709a2ab88114  DockTwin.zip
```

If the maintainer has published DockTwin.zip.sha256 for the same release, save
both files in one directory and run `shasum -a 256 -c DockTwin.zip.sha256`.
Do not install if the digest differs. A checksum detects unexpected bytes; it
does not authenticate an unsigned or untrusted publisher.

## Build and validate

On a Mac with the macOS 26 SDK:

```bash
./scripts/build.sh
(cd build && shasum -a 256 -c DockTwin.zip.sha256)
```

The build produces a universal (arm64 and x86_64), ad-hoc-signed ZIP and checksum.
The GitHub Actions build checks these artifacts but does not publish releases.
The published-release health check verifies the current ZIP's GitHub digest,
size, archive integrity and app version, and fetches both project pages and their
same-site links/assets. It does not execute the downloaded binary or test the UI.

Before releasing, manually test on macOS 14+ and macOS 26 where available:
launch, Accessibility on/off, both displays, light/dark appearance, fullscreen,
touch if available, update, and uninstall. Verify the app version matches the
tag. Test Apple silicon and Intel where available.

## Optional Apple notarization (maintainer only)

The normal CI build is not notarized. Do not claim that a build is notarized
until Apple has accepted it and the resulting distribution archive is verified.
Use a Mac with an active Developer ID Application signing certificate and an
authorized Apple Developer account. Do not put credentials in the repository.

1. Install the Developer ID Application certificate and private key in your
   local Keychain. Read Apple's [notarization documentation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
2. Set up a local keychain profile through `xcrun notarytool store-credentials DockTwinNotary`
   (enter credentials locally when requested; never paste credentials into GitHub).
3. Run:

   ```bash
   export DOCKTWIN_SIGN_IDENTITY="Developer ID Application: YOUR NAME (TEAMID)"
   export DOCKTWIN_NOTARY_PROFILE="DockTwinNotary"
   ./scripts/notarize.sh
   ```

4. Only use the versioned output under `build/notarized/` if the command
   succeeds (including stapler, codesign and Gatekeeper checks).
5. Upload the final `DockTwin.zip` and `DockTwin.zip.sha256` to a new draft
   release, test the actual downloaded file on a clean Mac, update the Homebrew
   cask digest, and publish after review. Do not replace existing released
   binaries silently. Update the install documentation to reflect the new
   signing status only after verification.

No Apple certificates or secrets are needed for ordinary CI.
