#!/usr/bin/env python3
"""Tiny line-JSON bridge between the QML editor and rust-analyzer's LSP."""

import json
import os
import re
import shutil
import subprocess
import sys
import threading
from pathlib import Path

PROJECT_NAME = re.compile(r"\d{4}-\d{2}-\d{2}-(foundations|beginner|intermediate|advanced|pro)")


def emit(message):
    print(json.dumps(message, ensure_ascii=False, separators=(",", ":")), flush=True)


def clean_string(value, limit):
    return str(value or "")[:limit]


def plain_insert(value, snippet):
    text = clean_string(value, 400)
    if snippet:
        text = re.sub(r"\$\{\d+:([^}]*)\}", r"\1", text)
        text = re.sub(r"\$\{\d+\}", "", text)
        text = re.sub(r"\$\d+", "", text)
    return text.replace(r"\$", "$")


def completion_items(result):
    raw = result.get("items", []) if isinstance(result, dict) else result
    if not isinstance(raw, list):
        return []
    output = []
    for item in raw[:40]:
        if not isinstance(item, dict):
            continue
        label = clean_string(item.get("label"), 100)
        if not label:
            continue
        edit = item.get("textEdit")
        if not isinstance(edit, dict):
            edit = {}
        replacement = edit.get("replace") or edit.get("range") or edit.get("insert")
        if not isinstance(replacement, dict):
            replacement = None
        raw_insert = edit.get("newText", item.get("insertText", label))
        output.append({
            "label": label,
            "detail": clean_string(item.get("detail"), 100),
            "insert": plain_insert(raw_insert, item.get("insertTextFormat") == 2),
            "range": replacement,
        })
        if len(output) == 6:
            break
    return output


class Bridge:
    def __init__(self, project, source_file=None):
        self.project = project
        self.uri = (source_file or project / "src/lib.rs").as_uri()
        self.ready = threading.Event()
        self.write_lock = threading.Lock()
        self.request_id = 10
        self.pending = {}
        self.version = 0
        self.opened = False
        rustup_analyzer = Path.home() / ".cargo/bin/rust-analyzer"
        analyzer = str(rustup_analyzer) if rustup_analyzer.is_file() else shutil.which("rust-analyzer")
        if analyzer is None:
            raise FileNotFoundError("rust-analyzer was not found")
        environment = os.environ.copy()
        environment["PATH"] = str(Path(analyzer).parent) + os.pathsep + environment.get("PATH", "")
        self.server = subprocess.Popen(
            [analyzer], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, cwd=project, env=environment,
        )
        threading.Thread(target=self.read_loop, daemon=True).start()
        self.send({
            "jsonrpc": "2.0", "id": 1, "method": "initialize",
            "params": {
                "processId": None,
                "rootUri": project.as_uri(),
                "workspaceFolders": [{"uri": project.as_uri(), "name": project.name}],
                "capabilities": {
                    "textDocument": {"completion": {"completionItem": {
                        "snippetSupport": False, "insertReplaceSupport": False,
                    }}}
                },
                "initializationOptions": {
                    "cargo": {"buildScripts": {"enable": False}},
                    "procMacro": {"enable": False},
                    "completion": {"autoimport": {"enable": False}},
                },
            },
        })

    def send(self, message):
        data = json.dumps(message, ensure_ascii=False, separators=(",", ":")).encode()
        with self.write_lock:
            self.server.stdin.write(f"Content-Length: {len(data)}\r\n\r\n".encode() + data)
            self.server.stdin.flush()

    def read_message(self):
        length = None
        while True:
            line = self.server.stdout.readline()
            if not line:
                return None
            if line in (b"\r\n", b"\n"):
                break
            if line.lower().startswith(b"content-length:"):
                length = int(line.split(b":", 1)[1].strip())
        if length is None or length > 4_000_000:
            return None
        body = self.server.stdout.read(length)
        if len(body) != length:
            return None
        return json.loads(body)

    def read_loop(self):
        try:
            while True:
                message = self.read_message()
                if message is None:
                    break
                if message.get("id") == 1 and "result" in message:
                    self.send({"jsonrpc": "2.0", "method": "initialized", "params": {}})
                    self.ready.set()
                    emit({"event": "ready"})
                elif "method" in message and "id" in message:
                    result = [] if message["method"] == "workspace/configuration" else None
                    self.send({"jsonrpc": "2.0", "id": message["id"], "result": result})
                elif message.get("id") in self.pending:
                    seq = self.pending.pop(message["id"])
                    emit({"event": "completions", "seq": seq,
                          "items": completion_items(message.get("result"))})
                elif message.get("method") == "textDocument/publishDiagnostics":
                    params = message.get("params") or {}
                    diagnostics = params.get("diagnostics") or []
                    errors = sum(1 for d in diagnostics if d.get("severity", 1) == 1)
                    emit({"event": "diagnostics", "errors": min(errors, 999)})
        except (BrokenPipeError, OSError, ValueError, json.JSONDecodeError):
            pass
        finally:
            self.ready.set()
            emit({"event": "stopped"})

    def handle(self, command):
        if not self.ready.wait(15) or self.server.poll() is not None:
            emit({"event": "error", "message": "rust-analyzer did not start"})
            return
        action = command.get("cmd")
        if action in ("open", "update"):
            content = command.get("text")
            if not isinstance(content, str) or len(content) > 300_000:
                return
            if not self.opened:
                self.version = 1
                self.opened = True
                self.send({"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
                    "textDocument": {"uri": self.uri, "languageId": "rust",
                                     "version": self.version, "text": content}}})
            else:
                self.version += 1
                self.send({"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
                    "textDocument": {"uri": self.uri, "version": self.version},
                    "contentChanges": [{"text": content}]}})
        if action in ("update", "complete") and self.opened:
            line = command.get("line")
            character = command.get("character")
            seq = command.get("seq")
            if not all(isinstance(v, int) and 0 <= v <= 1_000_000 for v in (line, character, seq)):
                return
            self.request_id += 1
            self.pending[self.request_id] = seq
            self.send({"jsonrpc": "2.0", "id": self.request_id,
                       "method": "textDocument/completion", "params": {
                           "textDocument": {"uri": self.uri},
                           "position": {"line": line, "character": character},
                       }})

    def close(self):
        self.server.terminate()
        try:
            self.server.wait(timeout=2)
        except subprocess.TimeoutExpired:
            self.server.kill()


def main():
    if len(sys.argv) not in (2, 3):
        return 2
    project = Path(sys.argv[1]).resolve()
    source_file = None
    if len(sys.argv) == 3:
        source_file = (project / sys.argv[2]).resolve()
        rustlings_root = Path.home() / ".local/share/rustling/rustlings"
        exercises_root = (project / "exercises").resolve()
        if project != rustlings_root.resolve() or exercises_root not in source_file.parents or not source_file.is_file():
            return 2
    allowed = Path.home() / "Documents/Daily Rust"
    daily = project.parent == allowed and PROJECT_NAME.fullmatch(project.name)
    learning = (project.parent == allowed / "puzzles"
                and re.fullmatch(r"[a-z0-9][a-z0-9-]{0,79}", project.name))
    if not (daily or learning or source_file is not None):
        return 2
    if not (project / "Cargo.toml").is_file():
        return 2
    try:
        bridge = Bridge(project, source_file)
    except FileNotFoundError:
        emit({"event": "error", "code": "analyzer_missing"})
        return 3
    try:
        for line in sys.stdin:
            if len(line) > 1_000_000:
                continue
            try:
                command = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(command, dict):
                if command.get("cmd") == "shutdown":
                    break
                bridge.handle(command)
    finally:
        bridge.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
