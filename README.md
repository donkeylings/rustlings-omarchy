# Rustling

See the [development roadmap](ROADMAP.md) for planned milestones and release criteria.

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

The bar and built-in editor work without Rust, rust-analyzer, or an external
editor. Without Cargo, **Run tests** explains that Rust is needed; without
rust-analyzer, the editor says why suggestions are unavailable. If VS Code is
missing, **Open in VS Code** opens Foot instead and explains the fallback. If
neither external program is installed, the popup points back to **Solve here**.

## Install from Git

```sh
omarchy plugin add https://github.com/donkeylings/rustling.git --enable
```

The plugin ID is `community.rustling`. Omarchy places it on the bar when enabled; use `omarchy bar move community.rustling --section center` to place it beside the clock and other center widgets.

### Update and check the active version

For an installation made with `omarchy plugin add`, run:

```sh
omarchy plugin update community.rustling
omarchy restart shell
```

The update command fetches the latest default branch and fast-forwards the
installed checkout. It refuses to overwrite local changes. Restarting the shell
loads the new QML; open Rustling from the bar to see the active version in the
popup. Compare it with `manifest.json` in the updated checkout.

For a linked development checkout, pull in that checkout instead:

```sh
git pull --ff-only
omarchy restart shell
```

Run `git pull --ff-only` from the linked repository. The link points to your
working tree, so a Git pull changes the plugin files directly. A shell restart
loads QML changes and refreshes the version shown in the popup. Keep the
checkout on the branch you intend to run; the version is read from that
branch's `manifest.json`.

### Migrate an older plugin ID

If your bar still uses an older Rustling plugin ID, find that ID in
`~/.config/omarchy/shell.json` under `bar.layout`. Install the current plugin
and run the included migration helper from this repository (skip the first
command if `community.rustling` is already installed):

```sh
omarchy plugin add https://github.com/donkeylings/rustling.git
python3 migrate-plugin-id.py --old-id YOUR_OLD_PLUGIN_ID
omarchy restart shell
```

The helper backs up `~/.config/omarchy/shell.json`, replaces the old bar entry
in its existing position, and keeps its settings, including your selected level.
If an installer already added a second `community.rustling` bar entry, the helper
removes that duplicate. It makes no change when no older entry exists. It does
not touch the dated puzzle projects in `~/Documents/Daily Rust/`, so your
solutions remain available under the same dates and levels. Check that the Rust
logo opens your puzzle before removing the old plugin folder. The helper only
changes the bar layout; it does not delete plugin folders or puzzle files.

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

## Use

Click the Rust logo on the bar, choose your level, and select **Solve here**. The editor autosaves. Press **Ctrl+Space** for Rust suggestions, use the arrow keys to select one, and press **Enter** to insert it. **Ctrl+S** saves; **Ctrl+Enter** runs `cargo test`. The Run tests button uses offline Cargo mode and stops after 30 seconds.

The built-in editor colors Rust keywords, types, strings, comments, numbers, and
macros, with line numbers beside the code. It shows only the source you edit.
New projects keep their tests separately in `tests/puzzle.rs` so `cargo test`
can run them in the background. Older dated projects with generated inline
tests still work: Rustling hides that test block in the built-in editor and
preserves it when saving your source. No existing project files are rewritten
just to open them.

Each puzzle shows a short learning goal. The catalog also records a stable ID,
topic, difficulty, and prerequisite puzzle IDs for the planned learning path.
The daily date-based selection is unchanged, and existing dated project files
remain readable.

**Open in VS Code** opens the same dated project. If VS Code is unavailable and Foot is installed, the button opens a terminal in that project instead.

## Develop

The repository root is the Omarchy plugin folder. `manifest.json` declares the bar widget. `BarWidget.qml` owns the icon; `Panel.qml` owns the popup and editor; `Puzzles.js` is the offline challenge catalog. `RustSyntax.js` colors the editor text and `EditorSource.js` preserves hidden tests in older projects. `lsp_bridge.py` translates small JSON messages from QML into rust-analyzer LSP requests. The two shell scripts create projects and run their tests.

For a local checkout, link it into Omarchy's user plugin directory:

```sh
ln -s "$PWD" ~/.config/omarchy/plugins/community.rustling
omarchy-shell shell rescanPlugins
omarchy plugin enable community.rustling --section center
```

The link command expects that destination to be empty. Omarchy does not watch files behind the link, and `omarchy-shell shell rescanPlugins` keeps cached QML, so run `omarchy restart shell` after editing QML files.

Add a puzzle in the appropriate level array in `Puzzles.js`. Each entry needs a
unique, permanent `id`, a `topic`, a `difficulty` matching its level, a
`prerequisites` array of existing puzzle IDs, and a `goal`, along with its title,
description, example, hint, Rust starter source, and tests. Use an empty
prerequisites array when a puzzle has no required earlier lesson. Do not rename
or reuse an ID: future progress records will refer to it. Keep UI labels in
`i18n/en.json`; other languages can be added as separate JSON catalogs. Run
`node tests/test_foundations.cjs` to check IDs, metadata, and prerequisites.

## Check

```sh
omarchy plugin validate .
python -m unittest discover -s tests
node tests/test_foundations.cjs
node tests/test_editor_source.cjs
node tests/test_rust_syntax.cjs
bash -n open-challenge.sh run-tests.sh
```
