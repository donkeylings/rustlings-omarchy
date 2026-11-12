#!/usr/bin/env bash
set -euo pipefail

[[ $# -eq 2 ]] || exit 2
day=$1 level=$2
[[ $day =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || exit 2
case "$level" in foundations|beginner|intermediate|advanced|pro) ;; *) exit 2 ;; esac

project="$HOME/Documents/Daily Rust/$day-$level"
if [[ ! -f "$project/Cargo.toml" ]]; then
  printf 'Open the editor first to create this puzzle project.\n'
  exit 2
fi
if [[ -x "$HOME/.cargo/bin/cargo" ]]; then
  cargo_bin="$HOME/.cargo/bin/cargo"
elif command -v cargo >/dev/null 2>&1; then
  cargo_bin=$(command -v cargo)
else
  printf 'Cargo is not installed. Run `omarchy pkg add rust` in a terminal, then try again.\n'
  exit 2
fi

result=$(mktemp)
trap 'rm -f "$result"' EXIT
set +e
timeout 30s "$cargo_bin" test --offline --color never --manifest-path "$project/Cargo.toml" > "$result" 2>&1
status=$?
set -e
tail -c 20000 "$result"
if [[ $status -eq 124 ]]; then
  printf '\nTests stopped after 30 seconds.\n'
fi
exit "$status"
