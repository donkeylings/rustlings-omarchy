# Rustling

See the [development roadmap](ROADMAP.md) for planned milestones and release criteria.

An Omarchy top-bar plugin for offline Rust coding challenges. Pick a skill level, choose the learning path or daily puzzle, then solve it in the built-in editor or open the project in VS Code. The editor saves your work and can run the included tests. Rust code suggestions come from rust-analyzer through a local Language Server Protocol bridge; no VS Code process is needed for them.

The offline catalog has ten zero-level Foundations puzzles, six Beginner puzzles, and five each at Intermediate, Advanced, and Pro. The Beginner learning-path arc teaches ownership and borrowing; the Intermediate arc teaches `Result` and `Option` for errors and overflow. Advanced adds trait implementation and generic iterator exercises; Pro adds scoped threads and deterministic frequency ranking. **Learning path** shows the first unfinished puzzle at your chosen level and lets you revisit any puzzle from the list. **Daily** selects by local calendar date and level, so it stays the same throughout the day. The four non-Foundations levels retain their original three-puzzle daily rotations, keeping existing dated projects associated with the same puzzle; the new lessons are available in the learning path. Passing tests mark a puzzle complete and offer the next unfinished one. Daily projects remain under `~/Documents/Daily Rust/<date>-<level>/`; new learning path projects live under `~/Documents/Daily Rust/puzzles/<puzzle-id>/`. Progress is saved in `~/.local/share/rustling/progress.json`. Reopening a project preserves its source file.

## Official Rustlings track

Choose **Rustlings** in the popup to play the first seven compile-fix exercises
from [rust-lang/rustlings](https://github.com/rust-lang/rustlings) in their
original order: `intro2` and `variables1` through `variables6`. Edit the
original Rust source in Rustling's built-in editor, reveal the upstream hint if
you need it, and press **Check exercise**. Rustling compiles and runs the file
with `rustc`; a successful check records progress and offers the next exercise.
Each exercise gets its own project under
`~/Documents/Daily Rust/puzzles/rustlings-<name>/`. This track uses the
learning path rather than the date-based daily rotation.

The source and hints come from Rustlings commit
`f7b9b3c5882a1a43275130b95142d94f847526f5`, reproduced by
`tools/import_rustlings.py`. They are licensed under MIT; the upstream license
is in `vendor/rustlings/LICENSE`. This first import covers the seven standalone
compile-fix exercises above. Rustlings' remaining exercises include inline
tests, Clippy checks, and one asynchronous exercise with input files; these
need runner support before they can join this track.
The track uses Rust edition 2024 and needs Rust 1.88 or newer, matching the
upstream project's minimum version.

## Compatibility

The supported baseline is **Omarchy 4.5.0-3 with its Quickshell 0.3.2**
(revision `2b4501a282689792b62e94f3fb30d8f512324fe6`). On this combination,
a fresh `omarchy plugin add` from SSH passes plugin validation, offline project
creation, Cargo tests, and progress saving with
`bash tests/fresh_install_smoke.sh`.
The running Omarchy shell also discovers `community.rustling` as an enabled bar
widget. The UI was previously exercised on Omarchy 4.0.6-1 with Quickshell
0.3.2, but that older combination has not been freshly checked against this
release. Other versions are unverified.

The widget uses `IpcHandler` from `Quickshell.Io` and reads its bundled English
strings with `FileView`; it does not require `ShellIpc` or
`Commons.Translations`.

The smoke test installs into a disposable home and removes it afterward. It
requires SSH read access to this private repository and Cargo for the test run;
it does not add a second widget to your real bar.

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
omarchy plugin add git@github.com:donkeylings/rustling.git --enable
```

The repository is private, so install with a GitHub account that has access and
an SSH key registered with that account. The plugin ID is
`community.rustling`. Omarchy places it on the bar when enabled; use
`omarchy bar move community.rustling --section center` to place it beside the
clock and other center widgets.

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
omarchy plugin add git@github.com:donkeylings/rustling.git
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

In Daily mode, your code is saved in `~/Documents/Daily Rust/<date>-foundations/`
and is preserved when reopening that day's puzzle. The selected skill level and
mode are saved by Omarchy. In Learning path mode, puzzles advance from your
saved completion; the ten-puzzle Foundations catalog no longer needs a date
change to reach its next lesson.

## Use

Click the Rust logo on the bar, choose your level, and select **Solve here**. Rust terms and examples in the goal, instructions, theory, and hints use the same syntax colors as the editor. The editor autosaves. Press **Ctrl+Space** to select Rust suggestions with the arrow keys and **Enter**; automatic suggestions can also be clicked. **Tab** inserts four spaces, and **Shift+Tab** removes up to four leading spaces. **Ctrl+S** saves; **Ctrl+Enter** runs `cargo test`. The Run tests button uses offline Cargo mode and stops after 30 seconds. Clicking the test output does not take keyboard focus from the editor.

When tests pass, Rustling saves completion for that puzzle and shows **Next
puzzle**. It opens the next unfinished puzzle at the selected level, even on the
same day. **Learning path** lists the level's puzzles with completion marks and
topics; select one to revisit it. **Daily** stays available, and a puzzle first
finished there reopens its original dated project when you revisit it from the
path. Finishing all puzzles at a level shows a completion message; you can
switch levels or revisit a solution.

The built-in editor colors Rust keywords, types, strings, comments, numbers, and
macros, with line numbers beside the code. It shows only the source you edit.
New projects keep their tests separately in `tests/puzzle.rs` so `cargo test`
can run them in the background. Older dated projects with generated inline
tests still work: Rustling hides that test block in the built-in editor and
preserves it when saving your source. No existing project files are rewritten
just to open them.

Each puzzle shows a short learning goal. The catalog also records a stable ID,
topic, difficulty, and prerequisite puzzle IDs. The daily date-based option
remains available, and existing dated project files remain readable.

**Open in VS Code** opens the selected puzzle project. If VS Code is unavailable and Foot is installed, the button opens a terminal in that project instead.

## Develop

The repository root is the Omarchy plugin folder. `manifest.json` declares the bar widget. `BarWidget.qml` owns the icon; `Panel.qml` owns the popup and editor; `Puzzles.js` is the offline challenge catalog, `BeginnerOwnership.js`, `IntermediateErrors.js`, and `AdvancedLessons.js` add learning-path exercises, and `Progress.js` selects the next puzzle. `progress.py` saves passing results. `RustSyntax.js` colors the editor text and `EditorSource.js` preserves hidden tests in older projects. `lsp_bridge.py` translates small JSON messages from QML into rust-analyzer LSP requests. The two shell scripts create projects and run their tests.

For a working copy, clone this repository separately from the installed plugin.
Install the plugin with Omarchy's command:

```sh
omarchy plugin add git@github.com:donkeylings/rustling.git --enable
```

Omarchy's plugin validator rejects symlinked plugin folders. After a change is
merged, use `omarchy plugin update community.rustling` to update the installed
checkout and `omarchy restart shell` if QML changes are not picked up.

### GitHub App identity for automation

Maintainers can use `tools/github_app.py` to commit, push, and open pull
requests as a dedicated GitHub App. Put its private key outside this repository
with owner-only permissions and create `~/.config/rustling-agent/config.json`:

```json
{
  "app_id": 5761580,
  "owner": "donkeylings",
  "repo": "rustling",
  "key_file": "~/.local/share/rustling-agent/github-app.pem"
}
```

Keep the key and config files readable only by your user. The helper requests
short-lived installation tokens and never saves them to Git configuration.
Run `python3 tools/github_app.py status` to check the installation. From an
isolated feature branch, use `python3 tools/github_app.py commit -m "Message"`,
`python3 tools/github_app.py push`, and `python3 tools/github_app.py gh pr create ...`.
The helper refuses to push `main`; normal Git and `gh` commands keep using
your own account.

Add a puzzle in the appropriate level array in `Puzzles.js` or its imported learning-path module. Keep the first three entries of each non-Foundations level in place because they determine dated daily puzzles. Each entry needs a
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
node tests/test_beginner_ownership.cjs
node tests/test_intermediate_errors.cjs
node tests/test_advanced_lessons.cjs
python3 -m unittest discover -s tests -p test_rustlings.py
node tests/test_editor_source.cjs
node tests/test_drafts.cjs
node tests/test_rust_syntax.cjs
bash -n open-challenge.sh run-tests.sh
bash tests/fresh_install_smoke.sh
```
