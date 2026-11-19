"""The automation must never fall back to a person's Git or gh identity."""
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch


SOURCE = Path(__file__).resolve().parents[1] / "tools/github_app.py"
SPEC = importlib.util.spec_from_file_location("github_app", SOURCE)
app = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(app)
SETTINGS = (5761580, "donkeylings", "rustlings-omarchy", Path("/unused/key.pem"))
LOGIN = "rustling-codex[bot]"
EMAIL = "356728296+rustling-codex[bot]@users.noreply.github.com"


class GitHubAppTests(unittest.TestCase):
    def common(self):
        return (patch.object(app, "config", return_value=SETTINGS),
                patch.object(app, "app_jwt", return_value="jwt"),
                patch.object(app, "identity", return_value=(182006177, LOGIN, EMAIL)))

    def test_commit_sets_both_author_and_committer(self):
        patches = self.common()
        with patches[0], patches[1], patches[2], patch.object(app.subprocess, "run") as run:
            run.return_value.returncode = 0
            self.assertEqual(app.main(["commit", "-m", "Update docs"]), 0)
        args, kwargs = run.call_args
        self.assertEqual(args[0], ["git", "commit", "-m", "Update docs"])
        self.assertEqual(kwargs["env"]["GIT_AUTHOR_NAME"], LOGIN)
        self.assertEqual(kwargs["env"]["GIT_AUTHOR_EMAIL"], EMAIL)
        self.assertEqual(kwargs["env"]["GIT_COMMITTER_NAME"], LOGIN)
        self.assertEqual(kwargs["env"]["GIT_COMMITTER_EMAIL"], EMAIL)

    def test_push_uses_app_token_and_https_without_leaking_it_in_arguments(self):
        patches = self.common()
        with patches[0], patches[1], patches[2], \
                patch.object(app, "installation_token", return_value="private-token"), \
                patch.object(app, "branch_name", return_value="chore/app"), \
                patch.object(app.subprocess, "run") as run:
            run.return_value.returncode = 0
            self.assertEqual(app.main(["push"]), 0)
        args, kwargs = run.call_args
        self.assertEqual(args[0], ["git", "push", "https://github.com/donkeylings/rustlings-omarchy.git",
                                   "HEAD:refs/heads/chore/app"])
        self.assertNotIn("private-token", repr(args))
        self.assertIn("GIT_CONFIG_VALUE_0", kwargs["env"])

    def test_gh_uses_installation_token(self):
        patches = self.common()
        with patches[0], patches[1], patches[2], \
                patch.object(app, "installation_token", return_value="private-token"), \
                patch.object(app.subprocess, "run") as run:
            run.return_value.returncode = 0
            self.assertEqual(app.main(["gh", "pr", "view", "1"]), 0)
        self.assertEqual(run.call_args.args[0], ["gh", "pr", "view", "1"])
        self.assertEqual(run.call_args.kwargs["env"]["GH_TOKEN"], "private-token")


if __name__ == "__main__":
    unittest.main()
