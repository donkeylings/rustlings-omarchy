#!/usr/bin/env python3
"""Persist verified puzzle completions in a small local JSON file."""
import datetime
import json
import os
from pathlib import Path
import re
import sys
import tempfile

ID = re.compile(r"[a-z0-9][a-z0-9-]{0,79}\Z")
DAY_PROJECT = re.compile(r"\d{4}-\d{2}-\d{2}-(foundations|beginner|intermediate|advanced|pro)\Z")


def valid_project(key, puzzle_id):
    return bool(DAY_PROJECT.fullmatch(key) or key == f"puzzles/{puzzle_id}")


def record(puzzle_id, project_key, home=None):
    if not ID.fullmatch(puzzle_id) or not valid_project(project_key, puzzle_id):
        raise ValueError("invalid puzzle or project key")
    home = Path(home) if home else Path.home()
    path = home / ".local/share/rustling/progress.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists():
        if path.stat().st_size > 1_000_000:
            raise ValueError("progress file is too large")
        data = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(data, dict) or not isinstance(data.get("completed"), dict):
            raise ValueError("invalid progress file")
    else:
        data = {"version": 1, "completed": {}}
    # Re-running tests must not replace the original project to revisit.
    if puzzle_id not in data["completed"]:
        data["completed"][puzzle_id] = {
            "project": project_key,
            "at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        }
        fd, temp = tempfile.mkstemp(prefix=".progress-", dir=path.parent)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as output:
                os.fchmod(output.fileno(), 0o600)
                json.dump(data, output, indent=2, sort_keys=True)
                output.write("\n")
                output.flush()
                os.fsync(output.fileno())
            os.replace(temp, path)
        finally:
            if os.path.exists(temp):
                os.unlink(temp)
    return data


if __name__ == "__main__":
    try:
        if len(sys.argv) != 3:
            raise ValueError("expected puzzle ID and project key")
        record(sys.argv[1], sys.argv[2])
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"Could not save puzzle progress: {error}", file=sys.stderr)
        sys.exit(1)
