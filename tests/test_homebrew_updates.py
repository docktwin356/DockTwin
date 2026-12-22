"""Run the update script with a fake home, brew and launchctl. Nothing on this Mac is changed."""
import os
import pathlib
import plistlib
import shutil
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).parents[1]
LABEL = "io.github.docktwin356.brew-update"


@unittest.skipUnless(shutil.which("plutil"), "macOS required")
class HomebrewTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = pathlib.Path(tmp.name)
        self.bin = self.dir / "bin"
        self.bin.mkdir()
        self.plist = self.dir / f"Library/LaunchAgents/{LABEL}.plist"
        self.calls = self.dir / "calls"
        self.calls.touch()
        self.fake("launchctl", f'echo "$@" >> "{self.calls}"; [ "$1" != print ]')
        self.fake("sleep", "")
        self.brew()
        text = (ROOT / "scripts/homebrew-updates.sh").read_text()
        self.assertIn("/opt/homebrew/bin/brew", text)
        self.script = self.dir / "updates.sh"
        self.script.write_text(text.replace("/opt/homebrew/bin/brew", str(self.bin / "brew")))

    def fake(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/bash\n" + body + "\n")
        path.chmod(0o755)

    def brew(self, listed="echo docktwin 1.3.1", outdated="true"):
        self.fake("brew", f'case "$1" in list) {listed} ;; outdated) {outdated} ;; esac')

    def run_script(self, *args):
        env = {"HOME": str(self.dir), "PATH": f"{self.bin}:/usr/bin:/bin"}
        return subprocess.run(["/bin/bash", str(self.script), *args], env=env, text=True, capture_output=True, timeout=30)

    def test_enable_and_disable(self):
        self.assertEqual(self.run_script("enable").returncode, 0)
        job = plistlib.loads(self.plist.read_bytes())
        self.assertEqual(job["StartCalendarInterval"], {"Hour": 12, "Minute": 0})
        self.assertEqual(job["ProgramArguments"][1:], ["upgrade", "--cask", "docktwin356/tap/docktwin"])
        self.assertIn("bootstrap", self.calls.read_text())
        self.assertEqual(self.run_script("disable").returncode, 0)
        self.assertFalse(self.plist.exists())

    def test_disable_says_when_the_job_keeps_running(self):
        self.assertEqual(self.run_script("disable").stdout, "Daily updates are off.\n")
        self.fake("launchctl", '[ "$1" = print ]')              # bootout fails, the job is still loaded
        result = self.run_script("disable")
        self.assertEqual((result.returncode, result.stdout), (1, ""))
        self.assertIn("until you log out", result.stderr)
        self.assertFalse(self.plist.exists())

    def test_broken_job_file_does_not_replace_the_old_one(self):
        self.plist.parent.mkdir(parents=True)
        self.plist.write_text("old")
        self.fake("plutil", "exit 1")
        self.assertNotEqual(self.run_script("enable").returncode, 0)
        self.assertEqual(self.plist.read_text(), "old")
        self.assertEqual([p.name for p in self.plist.parent.iterdir()], [self.plist.name])

    def test_retries_while_the_old_job_ends(self):
        self.fake("launchctl", f'echo "$1" >> "{self.calls}"; [ "$(grep -c bootstrap "{self.calls}")" -ge 3 ]')
        self.assertEqual(self.run_script("enable").returncode, 0)
        self.assertTrue(self.plist.exists())

    def test_rejected_job_leaves_nothing_behind(self):
        self.fake("launchctl", "exit 5")
        self.assertEqual(self.run_script("enable").returncode, 1)
        self.assertFalse(self.plist.exists())

    def test_check(self):
        result = self.run_script("check")
        self.assertEqual((result.returncode, result.stdout), (0, "Up to date: docktwin 1.3.1\n"))
        self.brew(outdated='echo "docktwin (1.3.1) != 1.4.0"; exit 1')
        result = self.run_script("check")
        self.assertEqual(result.returncode, 0)
        self.assertIn("1.4.0", result.stdout)
        self.brew(outdated="echo offline >&2; exit 1")
        result = self.run_script("check")
        self.assertEqual(result.returncode, 1)
        self.assertNotIn("Up to date", result.stdout)
        self.assertFalse(self.plist.exists())

    def test_needs_homebrew_installation(self):
        self.brew(listed="exit 1")
        result = self.run_script("enable")
        self.assertEqual(result.returncode, 1)
        self.assertIn("Install DockTwin with Homebrew first", result.stderr)
        self.assertFalse(self.plist.exists())
        os.remove(self.bin / "brew")
        self.assertIn("not found", self.run_script("enable").stderr)
        self.assertEqual(self.run_script().returncode, 2)


if __name__ == "__main__":
    unittest.main()
