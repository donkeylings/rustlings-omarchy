#!/usr/bin/env bash
set -euo pipefail

[[ $# -ge 7 && $# -le 9 ]] || exit 2
day=$1 level=$2 title=$3 description=$4 example=$5 source=$6 tests=$7
mode=${8:-code}
puzzle_id=${9:-}
[[ $day =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || exit 2
case "$level" in foundations|beginner|intermediate|advanced|pro|rustlings) ;; *) exit 2 ;; esac
case "$mode" in prepare|code) ;; *) exit 2 ;; esac
[[ $level != rustlings || -n $puzzle_id ]] || exit 2

if [[ -n $puzzle_id ]]; then
  [[ $puzzle_id =~ ^[a-z0-9][a-z0-9-]{0,79}$ ]] || exit 2
  project="$HOME/Documents/Daily Rust/puzzles/$puzzle_id"
else
  project="$HOME/Documents/Daily Rust/$day-$level"
fi
mkdir -p "$project/src"
if [[ ! -e "$project/Cargo.toml" ]]; then
  if [[ $level == rustlings ]]; then
    cat > "$project/Cargo.toml" <<'EOF'
[package]
name = "daily_rust"
version = "0.1.0"
edition = "2024"

[[bin]]
name = "rustlings_exercise"
path = "src/lib.rs"
EOF
  else
    cat > "$project/Cargo.toml" <<'EOF'
[package]
name = "daily_rust"
version = "0.1.0"
edition = "2021"
EOF
  fi
fi
if [[ ! -e "$project/src/lib.rs" ]]; then
  if [[ $level != rustlings ]]; then
    mkdir -p "$project/tests"
    if [[ ! -e "$project/tests/puzzle.rs" ]]; then
      printf 'use daily_rust::*;\n\n%s\n' "$tests" > "$project/tests/puzzle.rs"
    fi
  fi
  if [[ $level == rustlings ]]; then printf '%s' "$source" > "$project/src/lib.rs"
  else printf '%s\n' "$source" > "$project/src/lib.rs"; fi
fi
if [[ ! -e "$project/README.md" ]]; then
  if [[ $level == rustlings ]]; then
    printf '# %s\n\n%s\n\nOriginal file: %s\n\nUse Check exercise in Rustling to compile and run your solution.\n' "$title" "$description" "$example" > "$project/README.md"
  else
    printf '# %s\n\n%s\n\nExample: %s\n\nRun `cargo test` to check your solution.\n' "$title" "$description" "$example" > "$project/README.md"
  fi
fi

if [[ $mode == prepare ]]; then
  exit 0
elif command -v code >/dev/null 2>&1; then
  code --new-window "$project" >/dev/null 2>&1 &
elif command -v foot >/dev/null 2>&1; then
  foot -D "$project" sh -c 'printf "Project: %s\n" "$PWD"; exec "$SHELL"' >/dev/null 2>&1 &
  exit 10 # Opened Foot because VS Code is unavailable.
else
  printf 'Neither VS Code nor Foot is installed. Use Solve here in Rustling.\n'
  exit 11
fi
