#!/usr/bin/env python3
"""Refresh the bundled Rustlings snapshot from the official repository."""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REMOTE = "https://github.com/rust-lang/rustlings.git"
FILES = ("dev-Cargo.toml", "LICENSE")
TREES = ("exercises", "solutions")


def hashes(folder):
    if not folder.exists():
        return {}
    result = {}
    for path in folder.rglob("*"):
        if path.is_symlink():
            raise ValueError(f"Symlink in upstream snapshot: {path}")
        if path.is_file() and path.name != "REVISION":
            result[path.relative_to(folder).as_posix()] = hashlib.sha256(path.read_bytes()).hexdigest()
    return result


def prepare(source, destination):
    destination.mkdir()
    for tree in TREES:
        shutil.copytree(source / tree, destination / tree, symlinks=True)
    for name in FILES:
        shutil.copyfile(source / name, destination / name)

    # Reuse the same catalog and manifest parser that the plugin uses at run time.
    import sys
    sys.path.insert(0, str(ROOT))
    import rustlings_wrapper
    shutil.copyfile(rustlings_wrapper.upstream_info(source), destination / "info.toml")
    entries = rustlings_wrapper.metadata(destination)
    rustlings_wrapper.manifest(destination)
    raw = tomllib.loads((destination / "dev-Cargo.toml").read_text())
    bins = {item["name"] for item in raw["bin"]}
    for entry in entries:
        name, directory = entry["name"], entry.get("dir", "")
        if name not in bins or name + "_sol" not in bins:
            raise ValueError(f"Missing Cargo bin for {name}")
        if not (destination / "solutions" / directory / f"{name}.rs").is_file():
            raise ValueError(f"Missing reference solution for {name}")
        for input_file in entry.get("input_files", []):
            if not (destination / "exercises" / directory / input_file).is_file():
                raise ValueError(f"Missing input file for {name}: {input_file}")
    hashes(destination)
    return entries


def sync_snapshot(source, destination, revision):
    destination = Path(destination)
    if len(revision) != 40 or any(c not in "0123456789abcdef" for c in revision):
        raise ValueError("Expected a full upstream Git SHA")
    with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
        staged = Path(temp) / "snapshot"
        entries = prepare(source, staged)
        before, after = hashes(destination), hashes(staged)
        if before == after:
            return {"changed": False, "exercises": len(entries), "revision": (destination / "REVISION").read_text().strip()}
        (staged / "REVISION").write_text(revision + "\n")
        old_info = tomllib.loads((destination / "info.toml").read_text()) if destination.exists() else {"exercises": []}
        old_names = {entry["name"] for entry in old_info["exercises"]}
        new_names = {entry["name"] for entry in entries}
        backup = Path(temp) / "previous"
        if destination.exists():
            os.replace(destination, backup)
        try:
            os.replace(staged, destination)
        except OSError:
            if backup.exists():
                os.replace(backup, destination)
            raise
        return {"changed": True, "exercises": len(entries), "added": sorted(new_names - old_names),
                "removed": sorted(old_names - new_names), "files_changed": len({k for k in before.keys() | after.keys() if before.get(k) != after.get(k)}),
                "revision": revision}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, help="Local upstream checkout (for testing)")
    parser.add_argument("--destination", type=Path, default=ROOT / "upstream")
    args = parser.parse_args()
    if args.source:
        revision = subprocess.check_output(["git", "-C", str(args.source), "rev-parse", "HEAD"], text=True).strip()
        result = sync_snapshot(args.source, args.destination, revision)
    else:
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp) / "rustlings"
            subprocess.run(["git", "clone", "--quiet", "--depth", "1", REMOTE, str(source)],
                           check=True, timeout=90)
            revision = subprocess.check_output(["git", "-C", str(source), "rev-parse", "HEAD"], text=True).strip()
            result = sync_snapshot(source, args.destination, revision)
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
