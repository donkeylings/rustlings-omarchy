import shutil
import tempfile
import unittest
from pathlib import Path

from tools.sync_upstream import sync_snapshot


ROOT = Path(__file__).resolve().parents[1]


class SyncUpstreamTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.source = self.base / "source"
        self.target = self.base / "upstream"
        self.source.mkdir()
        (self.source / "rustlings-macros").mkdir()
        for folder in ("exercises", "solutions"):
            shutil.copytree(ROOT / "upstream" / folder, self.source / folder)
        for name in ("dev-Cargo.toml", "LICENSE"):
            shutil.copyfile(ROOT / "upstream" / name, self.source / name)
        shutil.copyfile(ROOT / "upstream/info.toml", self.source / "rustlings-macros/info.toml")

    def test_no_pr_for_same_content_and_detect_new_exercise(self):
        first = sync_snapshot(self.source, self.target, "a" * 40)
        self.assertTrue(first["changed"])
        self.assertEqual(first["exercises"], 95)
        self.assertFalse(sync_snapshot(self.source, self.target, "b" * 40)["changed"])
        self.assertEqual((self.target / "REVISION").read_text().strip(), "a" * 40)

        for folder in ("exercises", "solutions"):
            original = self.source / folder / "00_intro/intro2.rs"
            shutil.copyfile(original, self.source / folder / "00_intro/intro3.rs")
        info = self.source / "rustlings-macros/info.toml"
        info.write_text(info.read_text() + '\n[[exercises]]\nname = "intro3"\ndir = "00_intro"\ntest = false\nhint = "A new puzzle"\n')
        cargo = self.source / "dev-Cargo.toml"
        cargo.write_text(cargo.read_text().replace('bin = [', 'bin = [\n  { name = "intro3", path = "../exercises/00_intro/intro3.rs" },\n  { name = "intro3_sol", path = "../solutions/00_intro/intro3.rs" },', 1))
        result = sync_snapshot(self.source, self.target, "c" * 40)
        self.assertEqual(result["added"], ["intro3"])
        self.assertEqual(result["exercises"], 96)

    def test_reject_incomplete_upstream_without_touching_snapshot(self):
        sync_snapshot(self.source, self.target, "a" * 40)
        (self.source / "solutions/00_intro/intro2.rs").unlink()
        with self.assertRaises(ValueError):
            sync_snapshot(self.source, self.target, "b" * 40)
        self.assertTrue((self.target / "solutions/00_intro/intro2.rs").is_file())
        self.assertEqual((self.target / "REVISION").read_text().strip(), "a" * 40)

    def test_accept_root_info_layout(self):
        (self.source / "rustlings-macros/info.toml").rename(self.source / "info.toml")
        result = sync_snapshot(self.source, self.target, "a" * 40)
        self.assertTrue(result["changed"])
        self.assertEqual(result["exercises"], 95)


if __name__ == "__main__":
    unittest.main()
