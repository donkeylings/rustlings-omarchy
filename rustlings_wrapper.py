#!/usr/bin/env python3
"""Keep a learner workspace in sync with upstream Rustlings and run its CLI."""

import argparse
import hashlib
import json
import os
import re
import shutil
import signal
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
TEST_MODULE = re.compile(r"\n#\[cfg\(test\)\]\s*\nmod tests?\s*\{")
BIN_PATH = re.compile(r"(?:exercises|solutions)/(?:[A-Za-z0-9_]+/)?[A-Za-z0-9_]+\.rs")
SAFE = re.compile(r"^[A-Za-z0-9_]+$")
ANSI = re.compile(r"\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\)|[()][A-Za-z0-9])")


def atomic_text(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", dir=path.parent, delete=False) as tmp:
        tmp.write(content)
        name = tmp.name
    os.replace(name, path)


def atomic_copy(source, path):
    # An interrupted copy must not leave a partial file that looks like an edit.
    with tempfile.NamedTemporaryFile("wb", dir=path.parent, delete=False) as tmp:
        tmp.write(source.read_bytes())
        name = tmp.name
    os.replace(name, path)


def require_inside(source, relative):
    """Refuse upstream paths that could read or write outside the checkout."""
    # Upstream itself links dev-Cargo.toml to dev/Cargo.toml, so links that
    # stay inside the checkout are fine.
    if not (source / relative).resolve().is_relative_to(source.resolve()):
        raise ValueError(f"Upstream symlink leaves the checkout: {relative}")


def read_json(path, default):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return default


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def upstream_info(source):
    for relative in ("info.toml", "rustlings-macros/info.toml"):
        require_inside(source, relative)
        candidate = source / relative
        if candidate.is_file():
            return candidate
    raise ValueError("Upstream Rustlings info.toml is missing")


def metadata(source):
    require_inside(source, "info.toml")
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
        require_inside(source, folder)
        for path in (source / folder).rglob("*"):
            if path.is_symlink():
                raise ValueError(f"Upstream symlink rejected: {path}")
            if path.is_file():
                yield path.relative_to(source)


def check_manifest(cargo):
    """Cargo acts on this file, so accept only the shape Rustlings needs."""
    extra = set(cargo) - {"bin", "package", "dependencies", "profile", "lints"}
    extra |= set(cargo.get("package", {})) - {"name", "edition", "publish"}
    if extra:
        raise ValueError(f"Unexpected Cargo setting: {', '.join(sorted(extra))}")
    for target in cargo.get("bin", []):
        if set(target) != {"name", "path"} or not BIN_PATH.fullmatch(target["path"]):
            raise ValueError("Unexpected Cargo binary target")
    for spec in cargo.get("dependencies", {}).values():
        # Registry versions only: no git, path, or alternative registry sources.
        if not isinstance(spec, str) and set(spec) - {"version", "features", "default-features"}:
            raise ValueError("Unexpected Cargo dependency source")


def manifest(source):
    require_inside(source, "dev-Cargo.toml")
    raw = (source / "dev-Cargo.toml").read_text()
    raw = raw.split("\n", 1)[1].replace("../exercises/", "exercises/").replace("../solutions/", "solutions/")
    check_manifest(tomllib.loads(raw))
    return raw


def sync(source, revision):
    entries = metadata(source)
    cargo = manifest(source)
    previous = read_json(BASE, {})
    old = previous.get("files", {})
    prior_conflicts = set(previous.get("conflicts", []))
    new = {}
    conflicts = []
    files = [(source / rel, rel) for rel in source_files(source)]
    for entry in entries:
        for filename in entry.get("input_files", []):
            if not SAFE.fullmatch(filename.removesuffix(".txt")) or not filename.endswith(".txt"):
                raise ValueError("Invalid Rustlings input file")
            relative = Path("exercises") / entry.get("dir", "") / filename
            require_inside(source, relative)
            src = source / relative
            if not src.is_file():
                raise ValueError(f"Missing Rustlings input file {filename}")
            files.append((src, Path(filename)))
    WORK.mkdir(parents=True, exist_ok=True)
    for src, rel in files:
        key = rel.as_posix()
        dst = WORK / rel
        new[key] = digest(src)
        if dst.exists() and digest(dst) != old.get(key):
            if digest(dst) != new[key] and (old.get(key) != new[key] or key in prior_conflicts):
                conflicts.append(key)
            continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        atomic_copy(src, dst)
    atomic_text(WORK / "info.toml", (source / "info.toml").read_text())
    atomic_text(WORK / "Cargo.toml", cargo)
    if not (WORK / ".rustlings-state.txt").exists():
        atomic_text(WORK / ".rustlings-state.txt", f"DON'T EDIT THIS FILE!\n\n{entries[0]['name']}\n\n")
    atomic_text(BASE, json.dumps({"schema": 1, "revision": revision, "files": new,
                                  "conflicts": conflicts}, sort_keys=True))
    publish_status(entries, revision, conflicts)
    return len(conflicts)


def state(entries):
    try:
        lines = (WORK / ".rustlings-state.txt").read_text().splitlines()
        completed = set(lines[3:])
    except OSError:
        completed = set()
    return [e["name"] for e in entries if e["name"] in completed]


def tests_need_edits(relative):
    """Whether the starter exercise asks the learner to change its tests."""
    # Judge the upstream starter, so removing a TODO does not hide the answer.
    for source in (CACHE, BUILTIN, WORK):
        path = source / relative
        if path.is_file():
            found = TEST_MODULE.search(path.read_text())
            return bool(found) and "TODO" in path.read_text()[found.start():]
    return False


def publish_status(entries=None, revision=None, conflicts=None):
    baseline = read_json(BASE, {})
    if entries is None:
        entries = metadata(WORK)
    if revision is None:
        revision = baseline.get("revision", "")
    if conflicts is None:
        conflicts = [key for key in baseline.get("conflicts", [])
                     if key in baseline.get("files", {}) and (WORK / key).is_file()
                     and digest(WORK / key) != baseline["files"][key]]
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
        relative = f"exercises/{directory + '/' if directory else ''}{name}.rs"
        catalog.append({"id": name, "topic": directory.replace("_", " ").lstrip("0123456789 "),
                        "path": relative,
                        "hint": entry.get("hint", ""), "instructions": "\n".join(comments)[:4000],
                        "test": entry.get("test", True),
                        "hideTests": entry.get("test", True) and not tests_need_edits(relative),
                        "solution": f"solutions/{directory + '/' if directory else ''}{name}.rs"})
    result = {"revision": revision, "exercises": catalog, "completed": state(entries),
              "conflicts": conflicts, "updated": int(time.time())}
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
        # Always clone the fixed HTTPS source into a fresh directory. A cached
        # checkout's origin or Git config can be changed outside this plugin.
        with tempfile.TemporaryDirectory(dir=DATA) as temp:
            checkout = Path(temp) / "rustlings"
            subprocess.run(["git", "clone", "--depth", "1", REMOTE, str(checkout)],
                           check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20,
                           env=dict(os.environ, GIT_TERMINAL_PROMPT="0"))
            revision = subprocess.check_output(["git", "-C", str(checkout), "rev-parse", "HEAD"],
                                               text=True, timeout=5).strip()
            info = upstream_info(checkout)
            if info != checkout / "info.toml":
                (checkout / "info.toml").write_bytes(info.read_bytes())
            count = sync(checkout, revision)
            previous = Path(temp) / "previous-cache"
            if CACHE.exists():
                os.replace(CACHE, previous)
            try:
                os.replace(checkout, CACHE)
            except OSError:
                if previous.exists():
                    os.replace(previous, CACHE)
                raise
        atomic_text(LAST_CHECK, json.dumps({"at": time.time(), "revision": revision}))
        return f"Rustlings updated to {revision[:8]}" + (f"; {count} edited files preserved" if count else "")
    except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired,
            ValueError, KeyError, TypeError, AttributeError) as exc:
        atomic_text(LAST_CHECK, json.dumps({"at": time.time(), "error": type(exc).__name__}))
        return f"Update unavailable; existing exercises kept ({type(exc).__name__})"


def selected(name):
    entries = metadata(WORK)
    for entry in entries:
        if entry["name"] == name:
            return entry
    raise ValueError("Unknown exercise")


def snapshot():
    """Return the upstream files matching the workspace revision, if present."""
    revision = read_json(BASE, {}).get("revision")
    if revision == (BUILTIN / "REVISION").read_text().strip():
        return BUILTIN
    if (CACHE / ".git").is_dir():
        head = subprocess.run(["git", "-C", str(CACHE), "rev-parse", "HEAD"],
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True).stdout.strip()
        if head == revision:
            return CACHE
    return None


def reset_source(entry):
    source = snapshot()
    if source is None:
        # An interrupted update can leave the cache behind or ahead of the
        # workspace. Update now instead of waiting for the next daily check.
        refresh(force=True)
        source = snapshot()
    if source is None:
        raise ValueError("The saved upstream snapshot is unavailable and could not be downloaded")
    rel = Path("exercises") / entry.get("dir", "") / f"{entry['name']}.rs"
    original = source / rel
    current = WORK / rel
    if not original.is_file() or not current.is_file():
        raise ValueError(f"Exercise file is missing: {rel}")
    return rel, current, original


def reset_preview(name):
    rel, current, original = reset_source(selected(name))
    return {"path": rel.as_posix(), "current": current.read_text(),
            "original": original.read_text(), "current_hash": digest(current),
            "original_hash": digest(original)}


def reset(name, current_hash, original_hash):
    rel, current, original = reset_source(selected(name))
    if digest(current) != current_hash or digest(original) != original_hash:
        raise ValueError("Exercise changed since the preview; preview it again")
    state_file = WORK / ".rustlings-state.txt"
    lines = state_file.read_text().splitlines()
    if len(lines) < 3 or lines[0] != "DON'T EDIT THIS FILE!":
        raise ValueError("Rustlings progress state is invalid")
    backup_dir = DATA / "reset-backups"
    backup_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("wb", dir=backup_dir, prefix=f"{name}-", suffix=".rs", delete=False) as backup:
        backup.write(current.read_bytes())
        backup_path = Path(backup.name)
    atomic_text(current, original.read_text())
    completed = [item for item in lines[3:] if item and item != name]
    atomic_text(state_file, "\n".join(lines[:3] + [""] + completed) + "\n")
    publish_status()
    print(f"Reset {rel}; previous work saved to {backup_path}")


def check(command, env, timeout=120):
    """Run a check, stopping everything it started if it takes too long."""
    # The exercise binary is a grandchild; killing only the CLI would leave a
    # looping program running, so give the check its own process group.
    with subprocess.Popen(command, cwd=WORK, env=env, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True, errors="replace",
                          start_new_session=True) as process:
        try:
            output = process.communicate(timeout=timeout)[0]
        except BaseException:
            os.killpg(process.pid, signal.SIGKILL)
            raise
    return process.returncode, output


def run(name):
    selected(name)
    env = dict(os.environ, NO_COLOR="1", CARGO_TERM_COLOR="never")
    # Desktop processes may not inherit the shell's Cargo PATH setup.
    cargo_bin = Path(env.get("CARGO_HOME") or Path.home() / ".cargo") / "bin"
    env["PATH"] = os.pathsep.join((str(cargo_bin), env.get("PATH", os.defpath)))
    rustlings = shutil.which("rustlings", path=env["PATH"])
    if rustlings is None:
        print("Rustlings CLI was not found in PATH or Cargo's bin directory. "
              "Install it with `cargo install rustlings --locked`.")
        return 3
    # Rustlings runs Clippy on every check; rustup toolchains may lack it.
    cargo = shutil.which("cargo", path=env["PATH"])
    try:
        clippy = cargo and subprocess.run([cargo, "clippy", "--version"], cwd=WORK, env=env,
                                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                          timeout=30)
    except (OSError, subprocess.TimeoutExpired):
        clippy = None
    if not clippy or clippy.returncode != 0:
        print("Cargo's Clippy was not found; Rustlings needs it to check exercises. "
              "With rustup, install it with `rustup component add clippy`; "
              "otherwise install Rust with `omarchy pkg add rust`.")
        return 3
    try:
        code, output = check([rustlings, "run", name], env)
    except subprocess.TimeoutExpired:
        print("Rustlings check stopped after 120 seconds.")
        return 124
    print(ANSI.sub("", output)[-20000:])
    publish_status()
    return code


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    for command in ("ensure", "refresh", "status"):
        sub.add_parser(command)
    run_parser = sub.add_parser("run")
    run_parser.add_argument("name")
    preview_parser = sub.add_parser("reset-preview")
    preview_parser.add_argument("name")
    reset_parser = sub.add_parser("reset")
    reset_parser.add_argument("name")
    reset_parser.add_argument("current_hash")
    reset_parser.add_argument("original_hash")
    args = parser.parse_args()
    if args.command == "ensure":
        ensure()
        print(STATUS)
    elif args.command == "refresh":
        print(refresh())
    elif args.command == "status":
        ensure()
        print(json.dumps(publish_status()))
    elif args.command == "run":
        ensure()
        return run(args.name)
    elif args.command == "reset-preview":
        ensure()
        print(json.dumps(reset_preview(args.name)))
    else:
        ensure()
        reset(args.name, args.current_hash, args.original_hash)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError) as exc:
        print(f"Rustlings workspace error: {exc}", file=sys.stderr)
        sys.exit(2)
