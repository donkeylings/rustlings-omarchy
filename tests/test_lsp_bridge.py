import importlib.util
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


if __name__ == "__main__":
    unittest.main()
