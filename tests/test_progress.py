import importlib.util
import json
from pathlib import Path
import tempfile
import unittest


SPEC = importlib.util.spec_from_file_location("progress", Path(__file__).resolve().parents[1] / "progress.py")
progress = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(progress)


class ProgressTests(unittest.TestCase):
    def test_records_completion_once_and_preserves_original_project(self):
        with tempfile.TemporaryDirectory() as directory:
            first = progress.record("beginner-sum-evens", "2026-11-14-beginner", directory)
            second = progress.record("beginner-sum-evens", "puzzles/beginner-sum-evens", directory)
            path = Path(directory) / ".local/share/rustling/progress.json"
            self.assertEqual(first, second)
            self.assertEqual(json.loads(path.read_text()), first)
            self.assertEqual(first["completed"]["beginner-sum-evens"]["project"], "2026-11-14-beginner")
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)

    def test_rejects_bad_keys_and_preserves_malformed_progress(self):
        with tempfile.TemporaryDirectory() as directory:
            for key in ("../escape", "puzzles/other", "/tmp/escape"):
                with self.assertRaises(ValueError):
                    progress.record("beginner-sum-evens", key, directory)
            path = Path(directory) / ".local/share/rustling/progress.json"
            path.parent.mkdir(parents=True)
            path.write_text("broken")
            with self.assertRaises(json.JSONDecodeError):
                progress.record("beginner-sum-evens", "puzzles/beginner-sum-evens", directory)
            self.assertEqual(path.read_text(), "broken")


if __name__ == "__main__":
    unittest.main()
