"""Folder lists in the mirrored Dock."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

from test_dock import extract, line, run_swift

ROOT = Path(__file__).parents[1]


class FolderTests(unittest.TestCase):
    def test_folder_items(self):
        with tempfile.TemporaryDirectory() as tmp:
            locked = Path(tmp) / "locked"
            locked.mkdir()
            locked.chmod(0)
            try:
                run_swift("import Cocoa", line("struct FolderItem {"), extract("func folderItems("),
                          f"let root = URL(fileURLWithPath: {json.dumps(tmp, ensure_ascii=False)})", r"""
let fm = FileManager.default
func directory(_ name: String) throws -> URL {
    let url = root.appendingPathComponent(name)
    try fm.createDirectory(at: url, withIntermediateDirectories: false)
    return url
}
func file(_ dir: URL, _ name: String) throws -> URL {
    let url = dir.appendingPathComponent(name)
    try Data().write(to: url)
    return url
}
func entries(_ dir: URL, _ order: Int) -> [String] {
    folderItems(dir, order: order)!.map { $0.url.lastPathComponent }
}

let contents = try directory("contents")
assert(folderItems(contents, order: 1)?.isEmpty == true)
assert(folderItems(root.appendingPathComponent("missing"), order: 1) == nil)
assert(folderItems(root.appendingPathComponent("locked"), order: 1) == nil)
let plain = try file(contents, "plain")
assert(folderItems(plain, order: 1) == nil)
_ = try file(contents, ".dot")
let hidden = try file(contents, "hidden")
assert(chflags(hidden.path, UInt32(UF_HIDDEN)) == 0)
let sub = try directory("contents/sub")
_ = try directory("contents/Sample.app")
_ = try directory("contents/Text.rtfd")
try fm.createSymbolicLink(at: contents.appendingPathComponent("link"), withDestinationURL: sub)
let items = folderItems(contents, order: 1)!
let expected = ["link", "plain", "Sample.app", "sub", "Text.rtfd"]
assert(items.map { $0.url.lastPathComponent } == expected)
assert(items.map { $0.name } == expected.map { fm.displayName(atPath: contents.appendingPathComponent($0).path) })
assert(items[2].name == "Sample")
assert(items.filter { $0.folder }.map { $0.url.lastPathComponent } == ["sub"])
let alias = root.appendingPathComponent("alias")
try fm.createSymbolicLink(at: alias, withDestinationURL: contents)
assert(entries(alias, 1) == expected)

// Added, modified and created all have distinct orders. Both dates tie on the pictures.
let dates = try directory("dates")
for (name, created, modified) in [("Bild 10", 2, 4), ("Z", 3, 3), ("Bild 2", 2, 4), ("alpha", 1, 2)] {
    let url = try file(dates, name)
    try fm.setAttributes([.creationDate: Date(timeIntervalSince1970: 1600000000 + Double(created)),
                          .modificationDate: Date(timeIntervalSince1970: 1700000000 + Double(modified))],
                         ofItemAtPath: url.path)
    Thread.sleep(forTimeInterval: 0.05)
}
for order in [1, 0, 6, 99, -1] {
    assert(entries(dates, order) == ["alpha", "Bild 2", "Bild 10", "Z"])
}
assert(entries(dates, 2) == ["alpha", "Bild 2", "Z", "Bild 10"])
assert(entries(dates, 3) == ["Bild 2", "Bild 10", "Z", "alpha"])
assert(entries(dates, 4) == ["Z", "Bild 2", "Bild 10", "alpha"])

// Type descriptions depend on the system language.
let kinds = try directory("kinds")
let pdfs = ["B 2.pdf", "B 10.pdf"]
let texts = ["A.txt", "Z.txt"]
for name in (pdfs + texts).reversed() { _ = try file(kinds, name) }
func kind(_ name: String) throws -> String {
    try kinds.appendingPathComponent(name).resourceValues(forKeys: [.localizedTypeDescriptionKey]).localizedTypeDescription!
}
let comparison = try kind(pdfs[0]).localizedStandardCompare(kind(texts[0]))
assert(comparison != .orderedSame)
assert(entries(kinds, 5) == (comparison == .orderedAscending ? pdfs + texts : texts + pdfs))

for path in ["/Applications", "/Applications/Utilities"] {
    let merged = folderItems(URL(fileURLWithPath: path), order: 1)!
    let names = Set(merged.map { $0.name }), folders = merged.filter { $0.folder }.map { $0.name }
    assert(Set(merged.map { $0.url.path }).count == merged.count && Set(folders).count == folders.count)
    for base in [path, "/System" + path] {
        let urls = try fm.contentsOfDirectory(at: URL(fileURLWithPath: base), includingPropertiesForKeys: nil,
                                              options: .skipsHiddenFiles)
        for url in urls where url.pathExtension == "app" {
            assert(names.contains(fm.displayName(atPath: url.path)), url.path)
        }
    }
    if path == "/Applications" {
        let utilities = merged.filter { $0.url.lastPathComponent == "Utilities" }
        assert(utilities.count == 1 && utilities[0].folder && utilities[0].url.path == "/Applications/Utilities")
        // Safari is only a hidden link there. Its real place is the one macOS itself names.
        let safari = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari")
        assert(safari == nil || merged.contains { $0.url.path == safari!.path }, safari?.path ?? "")
    }
}

let large = try directory("large")
for i in 0..<3000 { _ = try file(large, "File \(i)") }
let start = ProcessInfo.processInfo.systemUptime
let result = folderItems(large, order: 1)!
let elapsed = ProcessInfo.processInfo.systemUptime - start
assert(result.count == 3000 && elapsed < 1.5, "\(result.count) in \(elapsed)s")
""")
            finally:
                locked.chmod(0o700)

    def test_order_from_the_dock(self):
        run_swift("import Cocoa", line("enum Kind {"), extract("func dockTile("), extract("func folderOrder("), r"""
var prefs: [String: Any] = [:]
func dockPref(_ key: String) -> Any? { prefs[key] }
func tile(_ path: String, _ more: [String: Any]) -> [String: Any] {
    ["tile-data": more.merging(["file-data": ["_CFURLString": "file://\(path)/", "_CFURLStringType": 15] as [String: Any]]) { a, _ in a }]
}
let downloads = URL(fileURLWithPath: "/Users/x/Downloads")
assert(folderOrder(downloads) == 1)
prefs = ["persistent-others": [tile("/Applications", ["arrangement": 5]), tile("/Users/x/Downloads", ["arrangement": 2]), tile("/tmp", [:])]]
assert(folderOrder(downloads) == 2 && folderOrder(URL(fileURLWithPath: "/Applications")) == 5)
assert(folderOrder(URL(fileURLWithPath: "/tmp")) == 1 && folderOrder(URL(fileURLWithPath: "/Users/x")) == 1)
""")

    def test_languages(self):
        """The Info.plist decides in which language macOS names files and asks for permission."""
        script = (ROOT / "scripts/build.sh").read_text()
        bundle = script[script.index("# macOS shows these once"):script.index("# Ad-hoc signature")]
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp) / "Test.app"
            program = app / "Contents/MacOS/DockTwin"
            program.parent.mkdir(parents=True)
            subprocess.run(["bash", "-euc", bundle.replace("io.github.docktwin356", "test.languages")], check=True,
                           env={**os.environ, "APP": str(app), "VERSION": "1.0", "MIN": "14.0"})
            code = [line("struct FolderItem {"), extract("func folderItems("), """
let names = folderItems(URL(fileURLWithPath: "/System/Applications"), order: 1)!.map { $0.name }
let questions = ["AppleEvents", "DownloadsFolder", "DocumentsFolder", "DesktopFolder", "RemovableVolumes", "NetworkVolumes"].map {
    Bundle.main.object(forInfoDictionaryKey: "NS\\($0)UsageDescription") as? String ?? "missing"
}
print(String(data: try! JSONSerialization.data(withJSONObject: ["names": names, "questions": questions]), encoding: .utf8)!)
"""]
            subprocess.run(["swiftc", "-", "-o", str(program)], input="\n".join(["import Cocoa", *code]), text=True, check=True, timeout=90)
            for language, calculator, dockdoor, folder in [("en", "Calculator", "asks DockDoor", "lists what is"),
                                                           ("de", "Rechner", "bittet DockDoor", "als Liste"),
                                                           ("fr", "Calculatrice", "asks DockDoor", "lists what is")]:
                run = subprocess.run([str(program), "-AppleLanguages", f"({language})"], capture_output=True, text=True, check=True)
                out = json.loads(run.stdout)
                self.assertIn(calculator, out["names"])
                for question, words in zip(out["questions"], [dockdoor] + [folder] * 5):
                    self.assertIn(words, question)


if __name__ == "__main__":
    unittest.main()
