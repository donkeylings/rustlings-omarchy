import json
import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

import rustlings_wrapper as wrapper


class RustlingsWrapperTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.original = (wrapper.DATA, wrapper.WORK, wrapper.BASE, wrapper.STATUS)
        self.addCleanup(self.restore)
        wrapper.DATA = Path(self.temp.name)
        wrapper.WORK = wrapper.DATA / "rustlings"
        wrapper.BASE = wrapper.DATA / "upstream-base.json"
        wrapper.STATUS = wrapper.DATA / "rustlings-status.json"

    def restore(self):
        wrapper.DATA, wrapper.WORK, wrapper.BASE, wrapper.STATUS = self.original

    def test_run_finds_cargo_install_without_shell_path(self):
        wrapper.ensure()
        home = Path(self.temp.name) / "home"
        for custom_home in (False, True):
            with self.subTest(custom_cargo_home=custom_home):
                cargo_home = home / ("custom-cargo" if custom_home else ".cargo")
                cargo_bin = cargo_home / "bin"
                cargo_bin.mkdir(parents=True)
                cli = cargo_bin / "rustlings"
                cargo = cargo_bin / "cargo"
                for tool in (cli, cargo):
                    tool.write_text("#!/bin/sh\nexit 0\n")
                    tool.chmod(0o755)
                environment = {"HOME": str(home), "PATH": "/usr/bin:/bin"}
                if custom_home:
                    environment["CARGO_HOME"] = str(cargo_home)
                with patch.dict(os.environ, environment, clear=True), \
                     patch.object(wrapper.subprocess, "run") as run, \
                     patch.object(wrapper, "check", return_value=(0, "check passed")) as check:
                    run.return_value.returncode = 0
                    self.assertEqual(wrapper.run("intro1"), 0)
                    self.assertEqual(run.call_args_list[0].args[0], [str(cargo), "clippy", "--version"])
                    self.assertEqual(check.call_args.args[0], [str(cli), "run", "intro1"])
                    child_env = check.call_args.args[1]
                    self.assertEqual(child_env["PATH"], f"{cargo_bin}:/usr/bin:/bin")
                    self.assertEqual(child_env["NO_COLOR"], "1")

    def test_run_reports_missing_clippy_before_rustlings(self):
        wrapper.ensure()
        cargo_bin = Path(self.temp.name) / "home/.cargo/bin"
        cargo_bin.mkdir(parents=True)
        tools = {}
        for name, script in (("rustlings", "exit 0"), ("cargo", "exit 1")):
            tools[name] = cargo_bin / name
            tools[name].write_text(f"#!/bin/sh\n{script}\n")
            tools[name].chmod(0o755)
        environment = {"HOME": str(cargo_bin.parent.parent), "PATH": "/nonexistent"}
        for cargo_present in (True, False):
            with self.subTest(cargo_present=cargo_present):
                if not cargo_present:
                    tools["cargo"].unlink()
                with patch.dict(os.environ, environment, clear=True), \
                     patch("builtins.print") as output, \
                     patch.object(wrapper, "check") as check:
                    self.assertEqual(wrapper.run("intro1"), 3)
                    self.assertIn("rustup component add clippy", output.call_args.args[0])
                    check.assert_not_called()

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
        wrapper.ensure()
        self.assertEqual(json.loads(wrapper.STATUS.read_text())["conflicts"],
                         ["exercises/00_intro/intro2.rs"])
        self.assertEqual(wrapper.sync(candidate, "new-revision"), 1)
        edited.write_text(upstream.read_text())
        wrapper.publish_status()
        self.assertEqual(json.loads(wrapper.STATUS.read_text())["conflicts"], [])

    def test_local_edit_is_not_reported_as_upstream_conflict(self):
        wrapper.ensure()
        edited = wrapper.WORK / "exercises/00_intro/intro2.rs"
        edited.write_text("// My answer\n")
        self.assertEqual(wrapper.sync(wrapper.BUILTIN, (wrapper.BUILTIN / "REVISION").read_text().strip()), 0)
        self.assertEqual(json.loads(wrapper.STATUS.read_text())["conflicts"], [])

    def test_refresh_never_uses_the_network(self):
        wrapper.ensure()
        edited = wrapper.WORK / "exercises/00_intro/intro2.rs"
        edited.write_text("// My answer stays here\n")
        with patch.object(wrapper.subprocess, "run", side_effect=AssertionError("network")), \
             patch.object(wrapper.subprocess, "Popen", side_effect=AssertionError("network")):
            self.assertIn("bundled", wrapper.refresh())
        self.assertEqual(edited.read_text(), "// My answer stays here\n")

    def test_workspace_from_another_revision_moves_to_the_bundled_one(self):
        wrapper.ensure()
        edited = wrapper.WORK / "exercises/00_intro/intro2.rs"
        edited.write_text("// My answer stays here\n")
        base = json.loads(wrapper.BASE.read_text())
        base["revision"] = "0" * 40
        wrapper.BASE.write_text(json.dumps(base))
        wrapper.ensure()
        self.assertEqual(json.loads(wrapper.BASE.read_text())["revision"], wrapper.pinned_revision())
        self.assertEqual(edited.read_text(), "// My answer stays here\n")

    def test_reset_previews_restores_and_marks_only_one_exercise_pending(self):
        wrapper.ensure()
        exercise = wrapper.WORK / "exercises/00_intro/intro2.rs"
        exercise.write_text("fn main() { println!(\"my work\"); }\n")
        state = wrapper.WORK / ".rustlings-state.txt"
        state.write_text("DON'T EDIT THIS FILE!\n\nintro2\n\nintro1\nintro2\n")
        preview = wrapper.reset_preview("intro2")
        self.assertIn("my work", preview["current"])
        self.assertNotIn("my work", preview["original"])
        wrapper.reset("intro2", preview["current_hash"], preview["original_hash"])
        self.assertEqual(exercise.read_text(), preview["original"])
        self.assertEqual(wrapper.state(wrapper.metadata(wrapper.WORK)), ["intro1"])
        backups = list((wrapper.DATA / "reset-backups").glob("intro2-*.rs"))
        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0].read_text(), preview["current"])

    def test_reset_works_when_workspace_is_on_another_revision(self):
        wrapper.ensure()
        base = json.loads(wrapper.BASE.read_text())
        base["revision"] = "0" * 40
        wrapper.BASE.write_text(json.dumps(base))
        self.assertEqual(wrapper.reset_preview("intro2")["path"], "exercises/00_intro/intro2.rs")

    def test_tests_with_todos_stay_editable_after_the_todo_is_removed(self):
        wrapper.ensure()
        (wrapper.WORK / "exercises/04_primitive_types/primitive_types4.rs").write_text("fn main() {}\n")
        hidden = {item["id"]: item["hideTests"] for item in wrapper.publish_status()["exercises"]}
        self.assertFalse(hidden["primitive_types4"])
        self.assertFalse(hidden["structs1"])
        self.assertTrue(hidden["if2"])

    def test_timed_out_check_stops_the_programs_it_started(self):
        wrapper.ensure()
        marker = Path(self.temp.name) / "survived"
        script = f"(sleep 1; touch '{marker}') & sleep 30"
        with self.assertRaises(subprocess.TimeoutExpired):
            wrapper.check(["sh", "-c", script], dict(os.environ), timeout=0.2)
        time.sleep(1.5)
        self.assertFalse(marker.exists())

    def test_leftover_program_holding_the_pipe_does_not_stall_the_check(self):
        wrapper.ensure()
        marker = Path(self.temp.name) / "survived"
        script = f"(sleep 2; touch '{marker}') & echo done"
        started = time.monotonic()
        code, output = wrapper.check(["sh", "-c", script], dict(os.environ), timeout=30)
        self.assertLess(time.monotonic() - started, 5)
        self.assertEqual((code, output), (0, "done\n"))
        time.sleep(2.5)
        self.assertFalse(marker.exists())

    def test_program_outside_the_group_cannot_hold_the_check(self):
        wrapper.ensure()
        pidfile = Path(self.temp.name) / "escaped.pid"
        script = f"setsid sh -c 'echo $$ > {pidfile}; exec sleep 30' & echo done"
        started = time.monotonic()
        try:
            code, output = wrapper.check(["sh", "-c", script], dict(os.environ), timeout=30)
            self.assertLess(time.monotonic() - started, 5)
            self.assertEqual((code, output), (0, "done\n"))
        finally:
            for _ in range(20):
                if pidfile.exists() and pidfile.read_text().strip():
                    break
                time.sleep(0.1)
            if pidfile.exists():
                try:
                    os.kill(int(pidfile.read_text()), 9)
                except (ProcessLookupError, ValueError):
                    pass

    def test_deadline_holds_while_a_program_keeps_the_pipe_open_silently(self):
        wrapper.ensure()
        started = time.monotonic()
        with self.assertRaises(subprocess.TimeoutExpired):
            wrapper.check(["sh", "-c", "sleep 30 & wait"], dict(os.environ), timeout=0.5)
        self.assertLess(time.monotonic() - started, 3)

    def test_rejects_upstream_content_that_reaches_outside_the_course(self):
        source = Path(self.temp.name) / "source"
        shutil.copytree(wrapper.BUILTIN, source)
        cargo = source / "dev-Cargo.toml"
        original = cargo.read_text()
        for old, new in (('publish = false', 'publish = false\nbuild = "x.rs"'),
                         ('[profile.release]', '[build-dependencies]\ncc = "1"\n[profile.release]'),
                         ('tokio = { version = "1",', 'tokio = { git = "https://example.invalid",'),
                         ('../exercises/00_intro/intro1.rs', '../exercises/../../intro1.rs')):
            with self.subTest(new=new):
                self.assertIn(old, original)
                cargo.write_text(original.replace(old, new, 1))
                with self.assertRaisesRegex(ValueError, "Cargo"):
                    wrapper.sync(source, "x")
        cargo.write_text(original)
        outside = Path(self.temp.name) / "outside"
        outside.mkdir()
        for name in ("dev-Cargo.toml", "info.toml", "solutions"):
            with self.subTest(symlink=name):
                real = outside / name
                (source / name).rename(real)
                (source / name).symlink_to(real)
                with self.assertRaisesRegex(ValueError, "symlink"):
                    wrapper.sync(source, "x")
                (source / name).unlink()
                real.rename(source / name)
        self.assertFalse(wrapper.WORK.exists())
        # Upstream's own layout: a link that stays inside the checkout.
        (source / "dev").mkdir()
        cargo.rename(source / "dev/Cargo.toml")
        cargo.symlink_to("dev/Cargo.toml")
        wrapper.sync(source, "x")
        self.assertTrue((wrapper.WORK / "Cargo.toml").is_file())

    def test_reset_rejects_stale_preview_without_replacing_file(self):
        wrapper.ensure()
        exercise = wrapper.WORK / "exercises/00_intro/intro2.rs"
        preview = wrapper.reset_preview("intro2")
        exercise.write_text("newer edit\n")
        with self.assertRaisesRegex(ValueError, "changed since the preview"):
            wrapper.reset("intro2", preview["current_hash"], preview["original_hash"])
        self.assertEqual(exercise.read_text(), "newer edit\n")
        self.assertFalse((wrapper.DATA / "reset-backups").exists())

    def test_terminal_escape_sequences_are_stripped(self):
        self.assertEqual(wrapper.ANSI.sub("", "\x1b[31mFAILED\x1b(B\x1b[m."), "FAILED.")

    def test_check_stops_a_program_that_prints_too_much(self):
        wrapper.ensure()
        started = time.time()
        with patch.object(wrapper, "MAX_OUTPUT", 100_000), \
             self.assertRaises(wrapper.OutputTooLarge) as caught:
            wrapper.check(["sh", "-c", "yes 'noise noise noise'"], dict(os.environ), timeout=30)
        self.assertLess(time.time() - started, 20)
        self.assertEqual(len(caught.exception.partial), 100_000)

    def test_check_returns_normal_output_under_the_limit(self):
        wrapper.ensure()
        code, output = wrapper.check(["sh", "-c", "echo hello; exit 3"], dict(os.environ))
        self.assertEqual((code, output), (3, "hello\n"))


if __name__ == "__main__":
    unittest.main()