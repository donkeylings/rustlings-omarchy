import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "migrate-plugin-id.py"
spec = importlib.util.spec_from_file_location("migrate_plugin_id", SCRIPT)
migration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(migration)


class MigrationTests(unittest.TestCase):
    def test_preserves_level_and_position_and_removes_duplicate(self):
        old = {"id": "example.rustling", "level": "advanced", "custom": True}
        config = {"bar": {"layout": {
            "center": [{"id": "omarchy.clock"}, old],
            "right": [{"id": "community.rustling", "level": "beginner"}],
        }}, "plugins": []}
        self.assertTrue(migration.migrate(config, {"example.rustling"}))
        self.assertEqual(config["bar"]["layout"]["center"][1], {
            "id": "community.rustling", "level": "advanced", "custom": True,
        })
        self.assertEqual(config["bar"]["layout"]["right"], [])

    def test_does_not_change_current_install(self):
        config = {"bar": {"layout": {"center": [
            {"id": "community.rustling", "level": "pro"},
        ]}}}
        self.assertFalse(migration.migrate(config, {"example.rustling"}))
        self.assertEqual(config["bar"]["layout"]["center"][0]["level"], "pro")

    def test_cli_backs_up_config_before_editing(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "shell.json"
            original = '{"bar":{"layout":{"center":[{"id":"example.daily-rust","level":"foundations"}]}}}\n'
            path.write_text(original)
            subprocess.run([sys.executable, str(SCRIPT), "--config", str(path),
                            "--old-id", "example.daily-rust"],
                           check=True, capture_output=True, text=True)
            backups = list(Path(folder).glob("shell.json.bak.rustling.*"))
            self.assertEqual(len(backups), 1)
            self.assertEqual(backups[0].read_text(), original)
            entry = json.loads(path.read_text())["bar"]["layout"]["center"][0]
            self.assertEqual(entry, {"id": "community.rustling", "level": "foundations"})


if __name__ == "__main__":
    unittest.main()
