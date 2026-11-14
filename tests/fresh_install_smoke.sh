#!/usr/bin/env bash
# Exercise a clean Git checkout and the complete offline puzzle CLI flow.
set -euo pipefail

[[ $# -le 1 ]] || { printf 'Usage: fresh_install_smoke.sh [git-url]\n' >&2; exit 2; }
source_repo=${1:-git@github.com:donkeylings/rustling.git}
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
user_home="$scratch/home"
plugin="$user_home/.config/omarchy/plugins/community.rustling"
original_home=$HOME
day=$(date +%F)

printf 'Omarchy: %s\n' "$(omarchy version)"
printf 'Quickshell: %s\n' "$(quickshell --version)"

mkdir -p "$user_home"
# The real installer runs in an isolated HOME; --yes avoids an interactive prompt.
HOME="$user_home" omarchy plugin add "$source_repo" --yes >/dev/null
omarchy plugin validate "$plugin"
jq -e '.id == "community.rustling" and .entryPoints.barWidget == "BarWidget.qml"' \
  "$plugin/manifest.json" >/dev/null

project="$user_home/Documents/Daily Rust/$day-foundations"
export HOME="$user_home"
export RUSTUP_HOME="${RUSTUP_HOME:-$original_home/.rustup}"
export CARGO_HOME="${CARGO_HOME:-$original_home/.cargo}"

"$plugin/open-challenge.sh" "$day" foundations 'Fresh install smoke' \
  'Return 42.' 'answer() → 42' 'pub fn answer() -> i32 { todo!() }' \
  '#[test]
fn answer_test() { assert_eq!(answer(), 42); }' prepare
test -f "$project/Cargo.toml"
test -f "$project/src/lib.rs"
test -f "$project/tests/puzzle.rs"

if "$plugin/run-tests.sh" "$day" foundations >"$scratch/failing-test.log" 2>&1; then
  printf 'Starter unexpectedly passed its tests.\n' >&2
  exit 1
fi
printf 'pub fn answer() -> i32 { 42 }\n' > "$project/src/lib.rs"
"$plugin/run-tests.sh" "$day" foundations >"$scratch/passing-test.log" 2>&1 || {
  cat "$scratch/passing-test.log" >&2
  exit 1
}
python3 "$plugin/progress.py" return-forty-two "$day-foundations"
jq -e --arg project "$day-foundations" \
  '.completed["return-forty-two"].project == $project' \
  "$user_home/.local/share/rustling/progress.json" >/dev/null

printf 'Fresh Omarchy install, plugin validation, offline Cargo tests, and progress save passed.\n'
