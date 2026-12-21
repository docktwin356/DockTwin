"""Exercise the actual pure Swift policies without opening a Dock or needing AX."""
import pathlib
import shutil
import subprocess
import unittest


@unittest.skipUnless(shutil.which("swift"), "Swift required")
class DockTests(unittest.TestCase):
    def test_display_and_fallback_policies(self):
        source = (pathlib.Path(__file__).parents[1] / "Sources/DockTwin.swift").read_text()
        def extract(marker):
            start = source.index(marker)
            return source[start:source.index("\n}", start)+2]
        code = extract("func mirrorTargets(") + "\n" + extract("struct SourceHold {") + """
let screens: [UInt32] = [1,2,3]
assert(mirrorTargets([1], real: nil, selected: 1, all: true).isEmpty)
assert(mirrorTargets(screens, real: 2, selected: nil, all: true) == [1,3])
assert(mirrorTargets(screens, real: nil, selected: 3, all: false) == [3])
assert(mirrorTargets(screens, real: 1, selected: 1, all: false) == [2])
assert(mirrorTargets(screens, real: 99, selected: 4, all: true) == [2,3])
var policy = SourceHold()
assert(!policy.hold(gotReal: false, trusted: true))
assert(!policy.hold(gotReal: true, trusted: true))
for _ in 1...4 { assert(policy.hold(gotReal: false, trusted: true)) }
assert(!policy.hold(gotReal: false, trusted: true))
assert(!policy.hold(gotReal: true, trusted: true))
assert(!policy.hold(gotReal: false, trusted: false))
"""
        subprocess.run(["swift", "-"], input=code, text=True, check=True, timeout=90)
