# Security policy

## Supported versions

Security fixes target the latest stable release of DockTwin. Please update to the
[current release](https://github.com/docktwin356/DockTwin/releases/latest) before
reporting a problem, where practical. Older releases may not receive fixes.

## Reporting a vulnerability

Please do not publish exploit details, logs containing private data, or sensitive
screenshots in a public issue.

- Use [Report a vulnerability](https://github.com/docktwin356/DockTwin/security/advisories/new)
  for a private report if GitHub private vulnerability reporting is enabled.
- If that option is unavailable, open an issue asking the maintainer for a private
  contact method, without including vulnerability details.

Include the DockTwin version, macOS version, expected and actual behavior,
minimal reproduction steps and impact. Redact personal information, credentials,
file paths and other sensitive data. The maintainer will review reports when
available; no response time is guaranteed.

## Downloads and permissions

Use the [official releases](https://github.com/docktwin356/DockTwin/releases) and
[verify the download](RELEASES.md#verify-a-download). Accessibility is optional
but enables features that interact with the real Dock. macOS asks whether
DockTwin may control DockDoor only if you turn on the window previews with it,
and whether it may look into Downloads, Documents, the Desktop or an external or
network drive only when you open such a folder in a copy: with a click, or by
moving to it in a list that is already unfolded.
Only grant access to a build you trust. A checksum verifies file integrity; it does not replace code signing,
notarization or trust in the publisher.

DockTwin is currently distributed without Apple notarization. See the release
documentation for the maintainer's signing and notarization process.
