#!/usr/bin/env bash
set -euo pipefail

[[ $# -ge 2 && $# -le 3 ]] || exit 2
day=$1 level=$2
puzzle_id=${3:-}
[[ $day =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || exit 2
case "$level" in foundations|beginner|intermediate|advanced|pro) ;; *) exit 2 ;; esac

if [[ -n $puzzle_id ]]; then
  [[ $puzzle_id =~ ^[a-z0-9][a-z0-9-]{0,79}$ ]] || exit 2
  project="$HOME/Documents/Daily Rust/puzzles/$puzzle_id"
else
  project="$HOME/Documents/Daily Rust/$day-$level"
fi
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
  exit 3
fi
if ! grep -q '#\[test\]' "$project/tests/puzzle.rs" 2>/dev/null &&
   ! grep -q '#\[test\]' "$project/src/lib.rs" 2>/dev/null; then
  printf 'Puzzle tests are missing; cannot mark this challenge complete.\n'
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
