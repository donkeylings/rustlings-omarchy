"""Check the offline Rustlings import and its compile-fix project flow."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
CATALOG = json.loads((ROOT / "Rustlings.js").read_text().split("var lessons = ", 1)[1])


class RustlingsTests(unittest.TestCase):
    def test_rustlings_requires_a_stable_exercise_id(self):
        puzzle = CATALOG[0]
        with tempfile.TemporaryDirectory() as home:
            env = dict(os.environ, HOME=home)
            prepared = subprocess.run([str(ROOT / "open-challenge.sh"), "2026-11-19",
                "rustlings", puzzle["title"], puzzle["description"], puzzle["example"],
                puzzle["source"], "", "prepare"], env=env, capture_output=True, text=True)
            checked = subprocess.run([str(ROOT / "run-tests.sh"), "2026-11-19", "rustlings"],
                env=env, capture_output=True, text=True)
            self.assertEqual(prepared.returncode, 2)
            self.assertEqual(checked.returncode, 2)
            self.assertFalse((Path(home) / "Documents").exists())

    def test_official_intro_catalog(self):
        self.assertEqual([puzzle["id"] for puzzle in CATALOG], [
            "rustlings-intro2", *[f"rustlings-variables{i}" for i in range(1, 7)]])
        for puzzle in CATALOG:
            self.assertEqual(puzzle["difficulty"], "rustlings")
            self.assertIn("fn main()", puzzle["source"])
            self.assertTrue(puzzle["hint"])
            self.assertTrue(puzzle["theory"])
            self.assertNotIn("#[test]", puzzle["source"])
            self.assertEqual(puzzle["tests"], "rustlings-compile-run")

    @unittest.skipUnless(shutil.which("rustc"), "Rust is required for the project smoke test")
    def test_compile_fix_progression_in_real_project(self):
        puzzle = CATALOG[0]
        with tempfile.TemporaryDirectory() as home:
            env = dict(os.environ, HOME=home)
            env.setdefault("RUSTUP_HOME", str(Path.home() / ".rustup"))
            env.setdefault("CARGO_HOME", str(Path.home() / ".cargo"))
            args = [str(ROOT / "open-challenge.sh"), "2026-11-19", "rustlings",
                    puzzle["title"], puzzle["description"], puzzle["example"],
                    puzzle["source"], puzzle["tests"], "prepare", puzzle["id"]]
            prepared = subprocess.run(args, env=env, capture_output=True, text=True, check=False)
            self.assertEqual(prepared.returncode, 0, prepared.stderr)
            project = Path(home) / "Documents/Daily Rust/puzzles" / puzzle["id"]
            self.assertEqual((project / "src/lib.rs").read_text(), puzzle["source"])
            self.assertFalse((project / "tests/puzzle.rs").exists())
            self.assertIn('path = "src/lib.rs"', (project / "Cargo.toml").read_text())
            runner = [str(ROOT / "run-tests.sh"), "2026-11-19", "rustlings", puzzle["id"]]
            failed = subprocess.run(runner, env=env, capture_output=True, text=True, check=False)
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn("printline", failed.stdout)
            (project / "src/lib.rs").write_text('fn main() { println!("Hello world!"); }\n')
            passed = subprocess.run(runner, env=env, capture_output=True, text=True, check=False)
            self.assertEqual(passed.returncode, 0, passed.stdout + passed.stderr)


if __name__ == "__main__":
    unittest.main()
