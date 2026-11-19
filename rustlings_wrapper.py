#!/usr/bin/env python3
"""Keep a learner workspace in sync with upstream Rustlings and run its CLI."""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent
BUILTIN = ROOT / "upstream"
DATA = Path(os.environ.get("RUSTLING_DATA_DIR", Path.home() / ".local/share/rustling"))
WORK = DATA / "rustlings"
CACHE = DATA / "upstream-git"
BASE = DATA / "upstream-base.json"
STATUS = DATA / "rustlings-status.json"
LAST_CHECK = DATA / "rustlings-last-check.json"
REMOTE = "https://github.com/rust-lang/rustlings.git"
SAFE = re.compile(r"^[A-Za-z0-9_]+$")
ANSI = re.compile(r"\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\))")


def atomic_text(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", dir=path.parent, delete=False) as tmp:
        tmp.write(content)
        name = tmp.name
    os.replace(name, path)


def read_json(path, default):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return default


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def metadata(source):
    info = tomllib.loads((source / "info.toml").read_text())
    entries = info["exercises"]
    if not entries or len({e["name"] for e in entries}) != len(entries):
        raise ValueError("Invalid Rustlings exercise list")
    for entry in entries:
        name, directory = entry["name"], entry.get("dir", "")
        if not SAFE.fullmatch(name) or (directory and not SAFE.fullmatch(directory)):
            raise ValueError("Invalid Rustlings exercise path")
        if not (source / "exercises" / directory / f"{name}.rs").is_file():
            raise ValueError(f"Missing Rustlings exercise {name}")
    return entries


def source_files(source):
    for folder in ("exercises", "solutions"):
        for path in (source / folder).rglob("*"):
            if path.is_symlink():
                raise ValueError(f"Upstream symlink rejected: {path}")
            if path.is_file():
                yield path.relative_to(source)


def manifest(source):
    raw = (source / "dev-Cargo.toml").read_text()
    raw = raw.split("\n", 1)[1].replace("../exercises/", "exercises/").replace("../solutions/", "solutions/")
    tomllib.loads(raw)
    return raw


def sync(source, revision):
    entries = metadata(source)
    cargo = manifest(source)
    previous = read_json(BASE, {})
    old = previous.get("files", {})
    new = {}
    conflicts = []
    WORK.mkdir(parents=True, exist_ok=True)
    files = [(source / rel, rel) for rel in source_files(source)]
    for entry in entries:
        for filename in entry.get("input_files", []):
            if not SAFE.fullmatch(filename.removesuffix(".txt")) or not filename.endswith(".txt"):
                raise ValueError("Invalid Rustlings input file")
            src = source / "exercises" / entry.get("dir", "") / filename
            if not src.is_file():
                raise ValueError(f"Missing Rustlings input file {filename}")
            files.append((src, Path(filename)))
    for src, rel in files:
        key = rel.as_posix()
        dst = WORK / rel
        new[key] = digest(src)
        if dst.exists() and digest(dst) != old.get(key):
            if digest(dst) != new[key]:
                conflicts.append(key)
            continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dst)
    atomic_text(WORK / "info.toml", (source / "info.toml").read_text())
    atomic_text(WORK / "Cargo.toml", cargo)
    if not (WORK / ".rustlings-state.txt").exists():
        atomic_text(WORK / ".rustlings-state.txt", f"DON'T EDIT THIS FILE!\n\n{entries[0]['name']}\n\n")
    atomic_text(BASE, json.dumps({"schema": 1, "revision": revision, "files": new}, sort_keys=True))
    publish_status(entries, revision, conflicts)
    return len(conflicts)


def state(entries):
    try:
        lines = (WORK / ".rustlings-state.txt").read_text().splitlines()
        completed = set(lines[3:])
    except OSError:
        completed = set()
    return [e["name"] for e in entries if e["name"] in completed]


def publish_status(entries=None, revision=None, conflicts=None):
    if entries is None:
        entries = metadata(WORK)
    if revision is None:
        revision = read_json(BASE, {}).get("revision", "")
    catalog = []
    for entry in entries:
        name = entry["name"]
        directory = entry.get("dir", "")
        source_path = WORK / "exercises" / directory / f"{name}.rs"
        comments = []
        for line in source_path.read_text().splitlines():
            if line.startswith("//"):
                comments.append(line[2:].lstrip())
            elif line.strip():
                break
        catalog.append({"id": name, "topic": directory.replace("_", " ").lstrip("0123456789 "),
                        "path": f"exercises/{directory + '/' if directory else ''}{name}.rs",
                        "hint": entry.get("hint", ""), "instructions": "\n".join(comments)[:4000],
                        "test": entry.get("test", True),
                        "solution": f"solutions/{directory + '/' if directory else ''}{name}.rs"})
    result = {"revision": revision, "exercises": catalog, "completed": state(entries),
              "conflicts": conflicts or [], "updated": int(time.time())}
    atomic_text(STATUS, json.dumps(result, indent=2) + "\n")
    return result


def ensure():
    if read_json(BASE, {}).get("schema") != 1 or not (WORK / "info.toml").exists():
        sync(BUILTIN, (BUILTIN / "REVISION").read_text().strip())
    else:
        publish_status()


def refresh(force=False):
    ensure()
    last = read_json(LAST_CHECK, {}).get("at", 0)
    if not force and time.time() - last < 86400:
        return "Already checked today"
    if shutil.which("git") is None:
        return "Git is unavailable; using bundled Rustlings exercises"
    try:
        if not (CACHE / ".git").exists():
            with tempfile.TemporaryDirectory(dir=DATA) as temp:
                checkout = Path(temp) / "rustlings"
                subprocess.run(["git", "clone", "--depth", "1", REMOTE, str(checkout)],
                               check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)
                if CACHE.exists():
                    shutil.rmtree(CACHE)
                os.replace(checkout, CACHE)
        else:
            subprocess.run(["git", "-C", str(CACHE), "fetch", "--depth", "1", "origin", "main"],
                           check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)
            subprocess.run(["git", "-C", str(CACHE), "reset", "--hard", "FETCH_HEAD"],
                           check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)
        revision = subprocess.check_output(["git", "-C", str(CACHE), "rev-parse", "HEAD"], text=True).strip()
        upstream = CACHE
        (upstream / "info.toml").write_bytes((upstream / "rustlings-macros/info.toml").read_bytes())
        count = sync(upstream, revision)
        atomic_text(LAST_CHECK, json.dumps({"at": time.time(), "revision": revision}))
        return f"Rustlings updated to {revision[:8]}" + (f"; {count} edited files preserved" if count else "")
    except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired, ValueError) as exc:
        atomic_text(LAST_CHECK, json.dumps({"at": time.time(), "error": type(exc).__name__}))
        return f"Update unavailable; existing exercises kept ({type(exc).__name__})"


def selected(name):
    entries = metadata(WORK)
    if name not in {entry["name"] for entry in entries}:
        raise ValueError("Unknown exercise")
    return entries


def run(name):
    selected(name)
    if shutil.which("rustlings") is None:
        print("Rustlings CLI is missing. Install it with `cargo install rustlings --locked`.")
        return 3
    env = dict(os.environ, NO_COLOR="1", CARGO_TERM_COLOR="never")
    try:
        result = subprocess.run(["rustlings", "run", name], cwd=WORK, env=env,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, errors="replace", timeout=120)
    except subprocess.TimeoutExpired:
        print("Rustlings check stopped after 120 seconds.")
        return 124
    print(ANSI.sub("", result.stdout)[-20000:])
    publish_status()
    return result.returncode


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    for command in ("ensure", "refresh", "status"):
        sub.add_parser(command)
    run_parser = sub.add_parser("run")
    run_parser.add_argument("name")
    args = parser.parse_args()
    if args.command == "ensure":
        ensure()
        print(STATUS)
    elif args.command == "refresh":
        print(refresh())
    elif args.command == "status":
        ensure()
        print(json.dumps(publish_status()))
    else:
        ensure()
        return run(args.name)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError) as exc:
        print(f"Rustlings workspace error: {exc}", file=sys.stderr)
        sys.exit(2)
