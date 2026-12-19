#!/usr/bin/env python3
"""Check the real public release and website without installing/running DockTwin."""

import hashlib
import io
import json
import plistlib
import re
import sys
import urllib.request
import zipfile
from html.parser import HTMLParser
from urllib.parse import urldefrag, urljoin, urlsplit

REPO = "docktwin356/DockTwin"
SITE = "https://docktwin356.github.io/DockTwin/"
API = f"https://api.github.com/repos/{REPO}/releases/latest"
DOWNLOAD = f"https://github.com/{REPO}/releases/latest/download/DockTwin.zip"
MAX_DOWNLOAD = 50 * 1024 * 1024


def get(url, limit=MAX_DOWNLOAD):
    request = urllib.request.Request(url, headers={"User-Agent": "DockTwin-release-health/1.0"})
    with urllib.request.urlopen(request, timeout=30) as response:
        if response.status != 200:
            raise ValueError(f"{url}: HTTP {response.status}")
        data = response.read(limit + 1)
    if not data or len(data) > limit:
        raise ValueError(f"{url}: unexpected response size")
    return data


def verify_release(release, archive):
    matches = [
        item for item in release["assets"]
        if item["name"] == "DockTwin.zip" and item["state"] == "uploaded"
    ]
    if len(matches) != 1:
        raise ValueError("Expected one uploaded DockTwin.zip")
    asset = matches[0]
    expected = asset.get("digest") or ""
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", expected):
        raise ValueError("GitHub release asset has no valid SHA-256 digest")
    if len(archive) != asset["size"]:
        raise ValueError("Download size differs from release metadata")
    actual = "sha256:" + hashlib.sha256(archive).hexdigest()
    if actual != expected:
        raise ValueError("SHA-256 mismatch (release may have changed during the check)")
    with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
        entries = bundle.infolist()
        if sum(item.file_size for item in entries) > 100 * 1024 * 1024:
            raise ValueError("Unexpected uncompressed archive size")
        bad = bundle.testzip()
        if bad:
            raise ValueError(f"Corrupt ZIP entry: {bad}")
        app = "DockTwin.app/Contents/"
        executable = bundle.getinfo(app + "MacOS/DockTwin")
        if executable.file_size == 0:
            raise ValueError("App executable is empty")
        info = plistlib.loads(bundle.read(app + "Info.plist"))
        if info["CFBundleIdentifier"] != "io.github.docktwin356":
            raise ValueError("Unexpected bundle identifier")
        if "v" + info["CFBundleShortVersionString"] != release["tag_name"]:
            raise ValueError("App version does not match release tag")
    return actual


class Links(HTMLParser):
    def __init__(self):
        super().__init__()
        self.urls = set()

    def handle_starttag(self, tag, attrs):
        for name, value in attrs:
            if name in {"href", "src", "poster"} and value:
                self.urls.add(value)


def site_links(page, content):
    parser = Links()
    parser.feed(content.decode("utf-8"))
    if DOWNLOAD not in parser.urls:
        raise ValueError(f"{page}: latest download link is missing")
    urls = set()
    for raw in parser.urls:
        url = urldefrag(urljoin(page, raw)).url
        parsed = urlsplit(url)
        if parsed.scheme == "https" and parsed.netloc == "docktwin356.github.io" and parsed.path.startswith("/DockTwin/"):
            urls.add(url)
    return urls


def main():
    release = json.loads(get(API, 1024 * 1024))
    archive = get(DOWNLOAD)
    digest = verify_release(release, archive)
    print(f"{release['tag_name']}: size, SHA-256, ZIP and bundle version OK ({digest})")
    pages = {SITE, urljoin(SITE, "de/")}
    links = set()
    for page in sorted(pages):
        links.update(site_links(page, get(page, 1024 * 1024)))
        print(f"Page OK: {page}")
    for url in sorted(links - pages):
        get(url)
        print(f"Asset/link OK: {url}")
    print("External social links and interactive macOS behavior are not tested.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Release health check failed: {exc}", file=sys.stderr)
        sys.exit(1)
