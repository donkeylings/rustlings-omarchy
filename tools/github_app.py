#!/usr/bin/env python3
"""Run Rustling Git/GitHub commands as its installed GitHub App.

Configuration lives in ~/.config/rustling-agent/config.json, never in Git.
The app key stays on disk; installation tokens exist only in child processes.
"""

import base64
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import Request, urlopen


CONFIG = Path.home() / ".config/rustling-agent/config.json"
API = "https://api.github.com"
AGENT = "rustling-github-app/1"
NAME = re.compile(r"[A-Za-z0-9_.-]+\Z")


def encode(value):
    return base64.urlsafe_b64encode(value).rstrip(b"=").decode("ascii")


def config():
    value = json.loads(CONFIG.read_text(encoding="utf-8"))
    app_id = value["app_id"]
    owner, repo = value["owner"], value["repo"]
    key = Path(value["key_file"]).expanduser()
    if (not isinstance(app_id, int) or app_id <= 0 or
            not isinstance(owner, str) or not NAME.fullmatch(owner) or
            not isinstance(repo, str) or not NAME.fullmatch(repo) or
            not key.is_file() or key.stat().st_mode & 0o077):
        raise ValueError("invalid app configuration or private-key permissions")
    return app_id, owner, repo, key


def app_jwt(app_id, key):
    now = int(time.time())
    header = encode(b'{"alg":"RS256","typ":"JWT"}')
    payload = encode(json.dumps({"iat": now - 60, "exp": now + 540,
                                 "iss": str(app_id)}, separators=(",", ":")).encode())
    unsigned = (header + "." + payload).encode("ascii")
    signature = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", str(key)], input=unsigned,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
    ).stdout
    return unsigned.decode("ascii") + "." + encode(signature)


def api(method, path, credential=None, body=None):
    headers = {"Accept": "application/vnd.github+json", "User-Agent": AGENT,
               "X-GitHub-Api-Version": "2022-11-28"}
    if credential:
        headers["Authorization"] = "Bearer " + credential
    data = json.dumps(body).encode() if body is not None else None
    if data is not None:
        headers["Content-Type"] = "application/json"
    request = Request(API + path, data=data, headers=headers, method=method)
    with urlopen(request, timeout=15) as response:
        return json.load(response)


def identity(settings, jwt):
    app_id, owner, repo, _ = settings
    app = api("GET", "/app", jwt)
    if app["id"] != app_id:
        raise ValueError("private key does not match configured app ID")
    installation = api("GET", f"/repos/{owner}/{repo}/installation", jwt)
    if installation["app_id"] != app_id:
        raise ValueError("app is not installed on the configured repository")
    login = app["slug"] + "[bot]"
    bot = api("GET", "/users/" + quote(login, safe=""))
    if bot["login"].lower() != login.lower():
        raise ValueError("could not verify app bot identity")
    email = f'{bot["id"]}+{bot["login"]}@users.noreply.github.com'
    return installation["id"], bot["login"], email


def installation_token(installation_id, jwt, repo):
    response = api("POST", f"/app/installations/{installation_id}/access_tokens",
                   jwt, {"repositories": [repo]})
    return response["token"]


def branch_name():
    branch = subprocess.run(["git", "symbolic-ref", "--quiet", "--short", "HEAD"],
                            check=True, stdout=subprocess.PIPE, text=True).stdout.strip()
    if branch in ("main", "master") or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._/-]*", branch):
        raise ValueError("push requires a safe feature branch, not main")
    return branch


def main(args):
    if not args or args[0] not in ("status", "commit", "push", "gh"):
        raise ValueError("usage: github_app.py status | commit ARGS... | push | gh ARGS...")
    settings = config()
    app_id, owner, repo, key = settings
    jwt = app_jwt(app_id, key)
    installation_id, login, email = identity(settings, jwt)
    if args[0] == "status":
        print(f"{login} <{email}> installed on {owner}/{repo} (installation {installation_id})")
        return 0
    if args[0] == "commit":
        if len(args) < 2:
            raise ValueError("commit requires git commit arguments")
        environment = dict(os.environ, GIT_AUTHOR_NAME=login, GIT_AUTHOR_EMAIL=email,
                           GIT_COMMITTER_NAME=login, GIT_COMMITTER_EMAIL=email)
        return subprocess.run(["git", "commit", *args[1:]], env=environment).returncode
    token = installation_token(installation_id, jwt, repo)
    environment = dict(os.environ)
    if args[0] == "push":
        if len(args) != 1:
            raise ValueError("push takes no arguments")
        branch = branch_name()
        basic = base64.b64encode(("x-access-token:" + token).encode()).decode()
        environment.update(GIT_CONFIG_COUNT="1",
                           GIT_CONFIG_KEY_0="http.https://github.com/.extraheader",
                           GIT_CONFIG_VALUE_0="AUTHORIZATION: basic " + basic,
                           GIT_TERMINAL_PROMPT="0")
        return subprocess.run(["git", "push", f"https://github.com/{owner}/{repo}.git",
                               f"HEAD:refs/heads/{branch}"], env=environment).returncode
    if len(args) < 2:
        raise ValueError("gh requires subcommand arguments")
    environment.update(GH_TOKEN=token, GITHUB_TOKEN=token)
    return subprocess.run(["gh", *args[1:]], env=environment).returncode


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (OSError, KeyError, ValueError, subprocess.CalledProcessError,
            HTTPError, URLError, json.JSONDecodeError) as error:
        # GitHub API errors and subprocess arguments can contain credentials;
        # report only the error type and HTTP status, never a request or token.
        if isinstance(error, HTTPError):
            print(f"GitHub App request failed (HTTP {error.code}).", file=sys.stderr)
        else:
            print(f"GitHub App command failed ({type(error).__name__}).", file=sys.stderr)
        sys.exit(1)
