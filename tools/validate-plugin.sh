#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

shell_dir="${OMARCHY_PATH:-/usr/share/omarchy}/shell"
if [[ ! -d "$shell_dir/Commons" || ! -d "$shell_dir/Ui" ]]; then
  printf 'Omarchy shell imports not found at %s\n' "$shell_dir" >&2
  exit 1
fi

omarchy plugin validate .

if command -v qmllint >/dev/null 2>&1; then
  qml_lint="$(command -v qmllint)"
elif [[ -x /usr/lib/qt6/bin/qmllint ]]; then
  qml_lint=/usr/lib/qt6/bin/qmllint
else
  printf 'qmllint is required (install qt6-declarative)\n' >&2
  exit 1
fi

# Omarchy's runtime maps `qs` to the shell directory. qmllint needs that
# mapping explicitly; keep the symlink outside the plugin folder so its
# symlink-free packaging rule still passes.
import_dir="$(mktemp -d)"
trap 'rm -rf "$import_dir"' EXIT
ln -s "$shell_dir" "$import_dir/qs"

"$qml_lint" -I "$import_dir" \
  --import error \
  --unresolved-type error \
  --inheritance-cycle error \
  --type-instantiated-recursively error \
  BarWidget.qml Panel.qml
