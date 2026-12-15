#!/usr/bin/env bash
# Point the installed plugin at a branch of its Git remote and reload the shell.
# Usage: bash tools/use-branch.sh [branch]   (default: dev)
set -euo pipefail

plugin_id=community.rustling
branch=${1:-dev}
installed="$HOME/.config/omarchy/plugins/$plugin_id"

if [[ ! -d "$installed/.git" ]]; then
  printf '%s is not installed as a Git checkout. Install it first with omarchy plugin add.\n' "$plugin_id" >&2
  exit 1
fi
if [[ -n $(git -C "$installed" status --porcelain) ]]; then
  printf 'Installed %s has local changes; commit or move them first.\n' "$plugin_id" >&2
  exit 1
fi

GIT_TERMINAL_PROMPT=0 git -C "$installed" fetch --quiet origin "$branch"
if git -C "$installed" show-ref --verify --quiet "refs/heads/$branch"; then
  git -C "$installed" switch --quiet "$branch"
  git -C "$installed" merge --quiet --ff-only "origin/$branch"
else
  git -C "$installed" switch --quiet --track "origin/$branch"
fi

omarchy restart shell
printf 'Rustling now runs %s at %s.\n' "$branch" "$(git -C "$installed" log -1 --format='%h %s')"
