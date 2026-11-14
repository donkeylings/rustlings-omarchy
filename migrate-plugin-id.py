#!/usr/bin/env python3
"""Move an older Rustling bar entry to the community.rustling plugin ID."""

import argparse
import json
import os
from pathlib import Path
import shutil
import tempfile
from datetime import datetime


NEW_ID = "community.rustling"


def migrate(config, old_ids):
    layout = config.get("bar", {}).get("layout", {})
    old_entries = [
        entry
        for section in layout.values()
        if isinstance(section, list)
        for entry in section
        if isinstance(entry, dict) and entry.get("id") in old_ids
    ]
    if not old_entries:
        return False

    # Keep the old entry's section and settings (including the selected level).
    # An installer may already have added a new default entry; drop that copy.
    first_old = old_entries[0]
    first_old["id"] = NEW_ID
    for section in layout.values():
        if not isinstance(section, list):
            continue
        section[:] = [
            entry for entry in section
            if entry is first_old or not (
                isinstance(entry, dict) and entry.get("id") in old_ids | {NEW_ID}
            )
        ]
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--config", type=Path,
        default=Path.home() / ".config/omarchy/shell.json",
        help="Omarchy shell config (default: ~/.config/omarchy/shell.json)",
    )
    parser.add_argument(
        "--old-id", action="append", required=True, dest="old_ids",
        help="Previous plugin ID from shell.json (repeat for multiple IDs)",
    )
    args = parser.parse_args()
    old_ids = set(args.old_ids)
    if NEW_ID in old_ids:
        parser.error(f"{NEW_ID} is already the current plugin ID")
    path = args.config.expanduser()
    original = path.read_bytes()
    config = json.loads(original)
    if not migrate(config, old_ids):
        print("No older Rustling bar entry found; nothing changed.")
        return

    backup = path.with_name(path.name + ".bak.rustling." + datetime.now().strftime("%Y%m%d%H%M%S"))
    with backup.open("xb") as output:
        output.write(original)
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent,
                                     prefix=path.name + ".", delete=False) as output:
        temporary = Path(output.name)
        json.dump(config, output, indent=2, ensure_ascii=False)
        output.write("\n")
    try:
        shutil.copymode(path, temporary)
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)
    print(f"Migrated Rustling bar entry. Backup: {backup}")


if __name__ == "__main__":
    main()
