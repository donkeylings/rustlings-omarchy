#!/usr/bin/env bash
set -euo pipefail

plugin_id=community.rustling
repository=git@github.com:donkeylings/rustlings-omarchy.git
installed="$HOME/.config/omarchy/plugins/$plugin_id"

if [[ -d "$installed/.git" && -n $(git -C "$installed" status --porcelain) ]]; then
  printf 'Installed %s has local changes; commit or move them before refreshing.\n' "$plugin_id" >&2
  exit 1
fi

scratch=$(mktemp -d)
restore_on_failure() {
  local status=$?
  if (( status != 0 )) && [[ -e "$scratch/previous" || -L "$scratch/previous" ]] &&
     [[ ! -e "$installed" && ! -L "$installed" ]]; then
    mv "$scratch/previous" "$installed"
    omarchy-shell shell rescanPlugins >/dev/null || true
    omarchy plugin enable "$plugin_id" >/dev/null || true
    printf 'Reinstall failed; restored the previous plugin checkout.\n' >&2
  fi
  rm -rf "$scratch"
}
trap restore_on_failure EXIT

# Check network access and the remote manifest before removing a working plugin.
GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -oBatchMode=yes}" \
  git clone --quiet --depth 1 "$repository" "$scratch/current"
omarchy plugin validate "$scratch/current"

if [[ -e "$installed" || -L "$installed" ]]; then
  cp -a "$installed" "$scratch/previous"
  omarchy plugin remove "$plugin_id" --yes
fi

omarchy plugin add "$repository" --enable --yes
omarchy restart shell
printf 'Rustling refreshed from %s.\n' "$repository"
