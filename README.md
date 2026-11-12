# Rustling

An Omarchy top-bar plugin for a small daily Rust coding challenge. Pick a skill level, read the prompt, then solve it in the built-in editor or open the project in VS Code. The editor saves your work and can run the included tests. Rust code suggestions come from rust-analyzer through a local Language Server Protocol bridge; no VS Code process is needed for them.

The offline catalog has ten zero-level Foundations puzzles and three puzzles at each of four other levels: Beginner, Intermediate, Advanced, and Pro. The challenge is selected by local calendar date and level, so it stays the same throughout the day. Foundations repeats after ten days; the other levels repeat after three days. Projects are stored under `~/Documents/Daily Rust/<date>-<level>/`. Reopening a project preserves its source file.

## Compatibility

The UI has been exercised on Omarchy 4.0.6-1 with Quickshell
0.3.2.r7.g2b4501a-1. The widget uses `IpcHandler` from `Quickshell.Io` and reads
its bundled English strings with `FileView`; it does not require `ShellIpc` or
`Commons.Translations`. Other Omarchy versions have not been verified.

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

If you already installed it, use `omarchy plugin update joonasm.rustling`. The plugin ID is `joonasm.rustling`. Omarchy places it on the bar when enabled; use `omarchy bar move joonasm.rustling --section center` to place it beside the clock and other center widgets.

## Foundations: daily puzzles from zero

Choose **Foundations** in the same skill-level row as Beginner, Intermediate,
Advanced, and Pro. There is no separate course tab, lesson navigation, or progress
tracker. Like the other levels, Foundations gives you one puzzle per local day.

The ten tiny exercises cover returning a number, `let`, parameters and addition,
`mut`, booleans, `if`/`else`, string literals, `for` loops, array indexing, and a
small final exercise. Each includes a plain-language explanation, a guided starter,
a hint, and tests. The explanation remains visible in the built-in editor.
Choose **Solve here**, edit the starter, then press **Run tests**. You only edit
the function; the supplied tests call it for you. Compiler warnings about unused
parameters in an unfinished starter are normal.

Your code is saved in `~/Documents/Daily Rust/<date>-foundations/` and is preserved
when reopening that day's puzzle. The selected skill level is saved by Omarchy.
The ten-puzzle catalog rotates by date, not by your completion or learning pace.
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
node tests/test_foundations.cjs
bash -n open-challenge.sh run-tests.sh
```
