import json
import shutil
import tempfile
import unittest
from pathlib import Path

import rustlings_wrapper as wrapper


class RustlingsWrapperTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.original = (wrapper.DATA, wrapper.WORK, wrapper.CACHE, wrapper.BASE, wrapper.STATUS, wrapper.LAST_CHECK)
        self.addCleanup(self.restore)
        wrapper.DATA = Path(self.temp.name)
        wrapper.WORK = wrapper.DATA / "rustlings"
        wrapper.CACHE = wrapper.DATA / "upstream-git"
        wrapper.BASE = wrapper.DATA / "upstream-base.json"
        wrapper.STATUS = wrapper.DATA / "rustlings-status.json"
        wrapper.LAST_CHECK = wrapper.DATA / "rustlings-last-check.json"

    def restore(self):
        wrapper.DATA, wrapper.WORK, wrapper.CACHE, wrapper.BASE, wrapper.STATUS, wrapper.LAST_CHECK = self.original

    def test_complete_catalog_and_private_tests(self):
        wrapper.ensure()
        catalog = json.loads(wrapper.STATUS.read_text())["exercises"]
        self.assertEqual(len(catalog), 95)
        self.assertEqual(catalog[0]["id"], "intro1")
        self.assertEqual(catalog[-1]["id"], "async1")
        self.assertEqual(sum(item["test"] for item in catalog), 52)
        self.assertTrue((wrapper.WORK / "solutions/00_intro/intro2.rs").is_file())
        self.assertTrue((wrapper.WORK / "scores_class_a.txt").is_file())

    def test_upstream_refresh_keeps_learner_edits_and_progress(self):
        wrapper.ensure()
        edited = wrapper.WORK / "exercises/00_intro/intro2.rs"
        edited.write_text("fn main() { println!(\"my work\"); }\n")
        state = wrapper.WORK / ".rustlings-state.txt"
        state.write_text("DON'T EDIT THIS FILE!\n\nintro2\n\nintro1\n")
        candidate = Path(self.temp.name) / "candidate"
        shutil.copytree(wrapper.BUILTIN, candidate)
        upstream = candidate / "exercises/00_intro/intro2.rs"
        upstream.write_text("fn main() { println!(\"new upstream\"); }\n")
        self.assertEqual(wrapper.sync(candidate, "new-revision"), 1)
        self.assertIn("my work", edited.read_text())
        result = json.loads(wrapper.STATUS.read_text())
        self.assertEqual(result["revision"], "new-revision")
        self.assertEqual(result["completed"], ["intro1"])
        self.assertEqual(result["conflicts"], ["exercises/00_intro/intro2.rs"])
        self.assertIn("new upstream", upstream.read_text())


if __name__ == "__main__":
    unittest.main()
