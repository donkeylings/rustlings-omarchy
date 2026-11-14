import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


MODULE_PATH = Path(__file__).resolve().parents[1] / "lsp_bridge.py"
SPEC = importlib.util.spec_from_file_location("lsp_bridge", MODULE_PATH)
bridge = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(bridge)


class CompletionConversionTests(unittest.TestCase):
    def test_snippets_become_plain_insertions(self):
        self.assertEqual(bridge.plain_insert("push(${1:value})$0", True), "push(value)")

    def test_completion_output_is_bounded_and_keeps_edit_range(self):
        edit_range = {"start": {"line": 0, "character": 2},
                      "end": {"line": 0, "character": 4}}
        source = [{"label": "<img src='https://example.invalid/x'>",
                   "textEdit": {"range": edit_range, "newText": "safe"}}] * 30
        items = bridge.completion_items({"items": source})
        self.assertEqual(len(items), 6)
        self.assertEqual(items[0]["range"], edit_range)
        self.assertEqual(items[0]["insert"], "safe")
        # Markup-shaped labels remain data; QML displays them as plain text.
        self.assertTrue(items[0]["label"].startswith("<img"))


class ProjectNameTests(unittest.TestCase):
    def test_every_level_project_is_accepted(self):
        for level in ["foundations", "beginner", "intermediate", "advanced", "pro"]:
            self.assertTrue(bridge.PROJECT_NAME.fullmatch(f"2026-11-12-{level}"), level)

    def test_unknown_names_are_rejected(self):
        for name in ["foundations", "2026-11-12-expert", "2026-11-12-foundations/..", "x2026-11-12-pro"]:
            self.assertIsNone(bridge.PROJECT_NAME.fullmatch(name), name)

    def test_missing_analyzer_emits_specific_error(self):
        with tempfile.TemporaryDirectory() as folder:
            home = Path(folder)
            project = home / "Documents/Daily Rust/2026-11-12-foundations"
            project.mkdir(parents=True)
            (project / "Cargo.toml").write_text('[package]\nname="test"\nversion="0.1.0"\n')
            env = dict(os.environ, HOME=str(home), PATH=str(home / "empty-bin"))
            result = subprocess.run([sys.executable, str(MODULE_PATH), str(project)],
                                    env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 3)
            self.assertEqual(json.loads(result.stdout),
                             {"event": "error", "code": "analyzer_missing"})

    def test_learning_project_is_accepted(self):
        with tempfile.TemporaryDirectory() as folder:
            home = Path(folder)
            project = home / "Documents/Daily Rust/puzzles/beginner-sum-evens"
            project.mkdir(parents=True)
            (project / "Cargo.toml").write_text('[package]\nname="test"\nversion="0.1.0"\n')
            env = dict(os.environ, HOME=str(home), PATH=str(home / "empty-bin"))
            result = subprocess.run([sys.executable, str(MODULE_PATH), str(project)],
                                    env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 3)


if __name__ == "__main__":
    unittest.main()
