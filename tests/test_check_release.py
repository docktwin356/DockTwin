import hashlib
import io
import plistlib
import unittest
import zipfile

from scripts.check_release import DOWNLOAD, SITE, site_links, verify_release


class ReleaseTests(unittest.TestCase):
    def make_archive(self, version="1.2.0"):
        output = io.BytesIO()
        with zipfile.ZipFile(output, "w") as archive:
            archive.writestr("DockTwin.app/Contents/MacOS/DockTwin", b"binary")
            archive.writestr("DockTwin.app/Contents/Info.plist", plistlib.dumps({
                "CFBundleIdentifier": "io.github.docktwin356",
                "CFBundleShortVersionString": version,
            }))
        data = output.getvalue()
        meta = {"tag_name": "v1.2.0", "assets": [{
            "name": "DockTwin.zip", "state": "uploaded", "size": len(data),
            "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
        }]}
        return meta, data

    def test_valid_release(self):
        meta, data = self.make_archive()
        self.assertEqual(verify_release(meta, data), meta["assets"][0]["digest"])

    def test_changed_bytes(self):
        meta, data = self.make_archive()
        with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
            verify_release(meta, bytes([data[0] ^ 1]) + data[1:])

    def test_wrong_version(self):
        meta, data = self.make_archive("1.0.0")
        with self.assertRaisesRegex(ValueError, "version"):
            verify_release(meta, data)

    def test_missing_digest(self):
        meta, data = self.make_archive()
        del meta["assets"][0]["digest"]
        with self.assertRaisesRegex(ValueError, "digest"):
            verify_release(meta, data)

    def test_website_assets(self):
        html = f'<a href="{DOWNLOAD}">Download</a><video poster="../img/poster.jpg" src="../img/demo.mp4"></video><a href="https://example.com/">Other</a>'
        self.assertEqual(site_links(SITE + "de/", html.encode()), {
            SITE + "img/poster.jpg", SITE + "img/demo.mp4"
        })

    def test_missing_download_link(self):
        with self.assertRaisesRegex(ValueError, "download link"):
            site_links(SITE, b"<html></html>")


if __name__ == "__main__":
    unittest.main()
