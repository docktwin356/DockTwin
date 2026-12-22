"""The published ZIP must also give a valid app when unzip unpacks it: unzip turns macOS attributes into extra files,
and an extra file breaks the signature."""
import pathlib
import re
import subprocess
import tempfile
import unittest
import zipfile

SCRIPTS = pathlib.Path(__file__).resolve().parent.parent / "scripts"


class ZipTests(unittest.TestCase):
    def test_no_extra_files(self):
        commands = [line for name in ("build.sh", "notarize.sh") for line in (SCRIPTS / name).read_text().splitlines()
                    if re.search(r"ditto -c -k .*DockTwin\.zip", line)]
        self.assertEqual(len(commands), 2)
        for command in commands:
            with self.subTest(command), tempfile.TemporaryDirectory() as tmp:
                app = pathlib.Path(tmp, "DockTwin.app")
                app.mkdir()
                (app / "file").write_text("x")
                subprocess.run(["xattr", "-w", "test", "1", app / "file"], check=True)
                subprocess.run(["bash", "-c", command], check=True,
                               env={"PATH": "/usr/bin:/bin", "BUILD": tmp, "APP": str(app), "TMP": tmp})
                with zipfile.ZipFile(pathlib.Path(tmp, "DockTwin.zip")) as z:
                    self.assertEqual(z.namelist(), ["DockTwin.app/", "DockTwin.app/file"])


if __name__ == "__main__":
    unittest.main()
