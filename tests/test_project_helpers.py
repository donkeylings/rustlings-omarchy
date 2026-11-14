"""Exercise real daily project helpers in an isolated HOME."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ProjectHelperTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.env = dict(os.environ, HOME=str(self.home))

    def prepare(self, day='2026-11-12', level='foundations', source='pub fn answer() -> i32 { 0 }'):
        return subprocess.run(['bash', str(ROOT / 'open-challenge.sh'), day, level,
                               'Title', 'Description', 'Example', source,
                               '#[test]\nfn answer_test() { assert_eq!(answer(), 42); }', 'prepare'],
                              env=self.env, capture_output=True, text=True)

    def test_foundations_daily_path_and_preserve_work(self):
        self.assertEqual(self.prepare().returncode, 0)
        project = self.home / 'Documents/Daily Rust/2026-11-12-foundations'
        self.assertTrue((project / 'Cargo.toml').is_file())
        source = project / 'src/lib.rs'
        self.assertNotIn('#[cfg(test)]', source.read_text())
        self.assertIn('answer_test', (project / 'tests/puzzle.rs').read_text())
        source.write_text('my saved work')
        self.assertEqual(self.prepare(source='new starter').returncode, 0)
        self.assertEqual(source.read_text(), 'my saved work')

    def test_legacy_inline_tests_are_not_replaced_or_duplicated(self):
        self.assertEqual(self.prepare().returncode, 0)
        project = self.home / 'Documents/Daily Rust/2026-11-12-foundations'
        source = project / 'src/lib.rs'
        legacy = 'pub fn answer() -> i32 { 42 }\n\n#[cfg(test)]\nmod tests {\n    use super::*;\n#[test]\nfn old_test() { assert_eq!(answer(), 42); }\n}\n'
        source.write_text(legacy)
        (project / 'tests/puzzle.rs').unlink()
        self.assertEqual(self.prepare(source='new starter').returncode, 0)
        self.assertEqual(source.read_text(), legacy)
        self.assertFalse((project / 'tests/puzzle.rs').exists())

    def test_other_levels_unchanged_and_independent(self):
        for level in ['foundations', 'beginner', 'intermediate', 'advanced', 'pro']:
            self.assertEqual(self.prepare(level=level).returncode, 0)
            self.assertTrue((self.home / f'Documents/Daily Rust/2026-11-12-{level}/src/lib.rs').exists())

    def test_learning_path_uses_separate_project_per_puzzle(self):
        for puzzle_id in ('beginner-sum-evens', 'beginner-reverse-words'):
            result = subprocess.run(['bash', str(ROOT / 'open-challenge.sh'), '2026-11-12',
                                     'beginner', 'Title', 'Description', 'Example',
                                     'pub fn answer() -> i32 { 42 }',
                                     '#[test]\nfn answer_test() { assert_eq!(answer(), 42); }',
                                     'prepare', puzzle_id], env=self.env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertTrue((self.home / f'Documents/Daily Rust/puzzles/{puzzle_id}/tests/puzzle.rs').exists())

    def test_runner_refuses_project_without_tests(self):
        self.assertEqual(self.prepare().returncode, 0)
        project = self.home / 'Documents/Daily Rust/2026-11-12-foundations'
        (project / 'tests/puzzle.rs').unlink()
        result = subprocess.run(['bash', str(ROOT / 'run-tests.sh'), '2026-11-12', 'foundations'],
                                env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)
        self.assertIn('Puzzle tests are missing', result.stdout)

    def test_invalid_project_keys_rejected_by_both_helpers(self):
        for day, level in [('2026-11-12', '../escape'), ('2026-11-12', ''),
                           ('2026-11-12', '/tmp/escape'), ('2026-11-12', 'x;touch bad'),
                           ('foundations', 'return-value'), ('bad-date', 'beginner'),
                           ('2026-11-12', 'unknown')]:
            with self.subTest(day=day, level=level):
                self.assertEqual(self.prepare(day, level).returncode, 2)
                result = subprocess.run(['bash', str(ROOT / 'run-tests.sh'), day, level], env=self.env,
                                        capture_output=True, text=True)
                self.assertEqual(result.returncode, 2)
        self.assertFalse((self.home / 'Documents').exists())

    def test_runner_selects_daily_foundations_project(self):
        self.assertEqual(self.prepare().returncode, 0)
        bindir = self.home / '.cargo/bin'
        bindir.mkdir(parents=True)
        cargo = bindir / 'cargo'
        # Test double only for argv/routing: NOT Rust verification.
        cargo.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\nexit 0\n')
        cargo.chmod(0o755)
        result = subprocess.run(['bash', str(ROOT / 'run-tests.sh'), '2026-11-12', 'foundations'],
                                env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(str(self.home / 'Documents/Daily Rust/2026-11-12-foundations/Cargo.toml'), result.stdout)
        self.assertIn('--offline', result.stdout)

    def test_missing_project_is_not_reported_as_success(self):
        result = subprocess.run(['bash', str(ROOT / 'run-tests.sh'), '2026-11-12', 'foundations'],
                                env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)
        self.assertIn('Open the editor first', result.stdout)

    def test_missing_cargo_reports_install_hint(self):
        self.assertEqual(self.prepare().returncode, 0)
        env = dict(self.env, PATH=str(self.home / 'empty-bin'))
        result = subprocess.run(['/usr/bin/bash', str(ROOT / 'run-tests.sh'),
                                 '2026-11-12', 'foundations'],
                                env=env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 3)
        self.assertIn('Cargo is not installed', result.stdout)

    def test_missing_external_editors_reports_builtin_option(self):
        self.assertEqual(self.prepare().returncode, 0)
        bindir = self.home / 'minimal-bin'
        bindir.mkdir()
        (bindir / 'mkdir').symlink_to('/usr/bin/mkdir')
        env = dict(self.env, PATH=str(bindir))
        result = subprocess.run(['/usr/bin/bash', str(ROOT / 'open-challenge.sh'),
                                 '2026-11-12', 'foundations', 'Title', 'Description',
                                 'Example', 'source', 'tests'],
                                env=env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 11)
        self.assertIn('Use Solve here', result.stdout)

    def test_foot_fallback_has_distinct_status(self):
        self.assertEqual(self.prepare().returncode, 0)
        bindir = self.home / 'minimal-bin'
        bindir.mkdir()
        (bindir / 'mkdir').symlink_to('/usr/bin/mkdir')
        foot = bindir / 'foot'
        foot.write_text('#!/usr/bin/sh\nexit 0\n')
        foot.chmod(0o755)
        env = dict(self.env, PATH=str(bindir))
        result = subprocess.run(['/usr/bin/bash', str(ROOT / 'open-challenge.sh'),
                                 '2026-11-12', 'foundations', 'Title', 'Description',
                                 'Example', 'source', 'tests'],
                                env=env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 10)


if __name__ == '__main__':
    unittest.main()
