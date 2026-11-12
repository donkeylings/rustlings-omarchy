# Rustling

An Omarchy top-bar plugin for a small daily Rust coding challenge. Pick a skill level, read the prompt, then solve it in the built-in editor or open the project in VS Code. The editor saves your work and can run the included tests. Rust code suggestions come from rust-analyzer through a local Language Server Protocol bridge; no VS Code process is needed for them.

The offline catalog currently has three puzzles at each of four levels: Beginner, Intermediate, Advanced, and Pro. The challenge is selected by local calendar date and level, so it stays the same throughout the day and repeats after three days at a given level. Projects are stored under `~/Documents/Daily Rust/<date>-<level>/`. Reopening a project preserves its source file.

## Requirements

- Omarchy with the Quickshell plugin API used by this repository
- Python 3 and Bash
- Rust and Cargo to run the tests
- rust-analyzer plus the Rust standard library source for suggestions
- VS Code or Foot only if you want to use the external editor button

With a Rustup toolchain, install the completion components using:

```sh
rustup component add rust-analyzer rust-src
```

Rustling looks for `~/.cargo/bin/rust-analyzer` first, then `rust-analyzer` on `PATH`. It does not download anything while running.

## Install from Git

```sh
omarchy plugin add https://github.com/donkeylings/rustling.git --enable
```

If you already installed it, use `omarchy plugin update community.rustling`. The plugin ID is `community.rustling`. Omarchy places it on the bar when enabled; use `omarchy bar move community.rustling --section centerEnd` to place it beside the clock and other center widgets.

## Use

Click the Rust logo on the bar, choose your level, and select **Solve here**. The editor autosaves. Press **Ctrl+Space** for Rust suggestions, use the arrow keys to select one, and press **Enter** to insert it. **Ctrl+S** saves; **Ctrl+Enter** runs `cargo test`. The Run tests button uses offline Cargo mode and stops after 30 seconds.

**Open in VS Code** opens the same dated project. If VS Code is unavailable and Foot is installed, the button opens a terminal in that project instead.

## Develop

The repository root is the Omarchy plugin folder. `manifest.json` declares the bar widget. `BarWidget.qml` owns the icon; `Panel.qml` owns the popup and editor; `Puzzles.js` is the offline challenge catalog. `lsp_bridge.py` translates small JSON messages from QML into rust-analyzer LSP requests. The two shell scripts create projects and run their tests.

For a local checkout, link it into Omarchy's user plugin directory:

```sh
ln -s "$PWD" ~/.config/omarchy/plugins/community.rustling
omarchy-shell shell rescanPlugins
omarchy plugin enable community.rustling --section centerEnd
```

The link command expects that destination to be empty. If a file change does not hot reload through the link, run `omarchy-shell shell rescanPlugins` or `omarchy restart shell`.

Add a puzzle in the appropriate level array in `Puzzles.js`. Each entry needs a title, description, example, hint, Rust starter source, and tests. Keep user-facing strings in `i18n/en.json`; other languages can be added as separate JSON catalogs.

## Check

```sh
omarchy plugin validate .
python -m unittest discover -s tests
bash -n open-challenge.sh run-tests.sh
```
