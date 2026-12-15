# Rustling

> [!IMPORTANT]
> ## Thank you, Rustlings! 🦀
>
> This plugin is built on the official [**Rustlings**](https://github.com/rust-lang/rustlings) course. The exercises, hints, reference solutions, and the checker that runs them are all the work of the Rustlings authors and contributors, shared under the [MIT license](upstream/LICENSE). Without them, this plugin would not exist.
>
> Rustling is an independent community plugin. It is not an official Rustlings or Rust project, and it is not affiliated with or endorsed by them. Please report problems with the plugin [here](https://github.com/donkeylings/rustlings-omarchy/issues), and problems with the exercises [to Rustlings](https://github.com/rust-lang/rustlings/issues).

See the [roadmap](ROADMAP.md) for product work and the Omarchy marketplace release gates.

Rustling puts the [official Rustlings](https://github.com/rust-lang/rustlings) learning path in the Omarchy top bar. The popup follows Rustlings' exercise order and shows its instructions, hints, completion state, and reference solutions. Solve exercises in the built-in Rust editor with syntax colors, then press **Run**. The check is performed by the installed Rustlings CLI, including its compile, test, Clippy, and runtime rules.

![A Rustlings exercise open in Rustling's editor below the Omarchy top bar, with task notes, syntax-colored code, and compiler output](preview.png)

![The Rustling popup below the Omarchy top bar, showing the learning path with completed and pending exercises and the Show hint, Solve, Reset and Use popup buttons](preview-popup.png)

The plugin bundles the complete upstream exercise path, hints, and solutions under `upstream/`; `upstream/REVISION` records the reviewed source commit, and `upstream/LICENSE` carries the MIT license. It works offline after installation and never downloads course code while you use it. New Rustlings exercises arrive with plugin releases, which update the bundled snapshot. When that happens, your workspace moves to the new revision, and exercise files you have edited are kept. If you changed a file that upstream also changed, the newer upstream copy is in the plugin's `upstream/` folder. The popup shows the upstream revision.

If an upstream update changes an exercise you edited, the learning path marks it **upstream changed**. Open that exercise in Solve mode and choose **Compare upstream** to read the newer version below your editable code. Your edits stay in place. The marker remains until your file matches the newer upstream version or you reset the exercise.

Rustling's own QML, Python, JavaScript, and scripts are MIT licensed under the root [`LICENSE`](LICENSE). The bundled Rustlings exercise and solution files remain under the upstream [MIT license](upstream/LICENSE), with the upstream copyright notice preserved separately.

## Requirements

- Omarchy with the shell plugin commands and a top bar.
- Git and Python 3.11 or newer. Python's `tomllib` reads the official Rustlings exercise catalog.
- Rust, Cargo, Clippy, and the official Rustlings CLI. Rustlings performs the exercise checks; the plugin does not bundle the CLI.

## Install

Install Rust and the official Rustlings CLI, then add the plugin:

```sh
omarchy pkg add rust
cargo install rustlings --locked
omarchy plugin add https://github.com/donkeylings/rustlings-omarchy.git --enable
omarchy restart shell
```

Rustlings runs Clippy on every check. The `rust` package includes it; if your Rust comes from rustup instead, add it with `rustup component add clippy`. Rustling reports a missing Clippy before running a check.

Click the Rust logo on the bar. Rustling creates `~/.local/share/rustling/rustlings/` from its bundled snapshot on first use. Your exercises and Rustlings' `.rustlings-state.txt` live there. The bundled catalog has the same learning order as the upstream repository. The source files are ordinary Rustlings exercise files, and the workspace can also be used with `rustlings` in a terminal.

Select any exercise and use **Solve**. Rustling immediately checks the exercise and shows the compiler or test output in the editor; after editing, press **Run** or **Ctrl+Enter** to check again. Choose **Open window** to move the current view into a normal desktop window, which Hyprland tiles with other windows by default; it gives longer exercises more editor and instruction space. Long TODO comments inside the code also appear in a wrapped **Task notes** section there. Use **Use popup** to return without losing the current exercise. The window can be resized or scrolled when its content is taller than the screen. Use the arrow above compiler output to expand or collapse its height when reading longer errors. For exercises such as `if2` that ask you to read their tests, use **View tests** in Solve mode to switch between the editable code and a read-only, syntax-colored view of the exercise's test module. The tests remain in the file on disk when you edit or run the exercise. When an exercise has a TODO inside its tests, such as `primitive_types4`, the tests appear in the editor so you can complete them. The source file's task comments are shown in the editor, while the basic view keeps the exercise list clear of a repeated TODO box. After a successful check, the green **Next exercise** button opens the next unfinished exercise directly in the editor and checks it. The learning-path list centers on your selected exercise when you open the popup or return from the editor. **Enter** keeps the current indentation and adds a level after an opening bracket. **Tab** inserts four spaces, or indents every selected line; **Shift+Tab** removes up to four leading spaces from each. After a check, lines with compiler errors, warnings, or test panics are highlighted and listed under the editor; click a message to jump to it. The highlights clear when you edit. **Reveal reference solution** asks for confirmation before showing the upstream answer. **Reset…** previews your current file and the starter version, then restores the starter and marks that exercise pending after confirmation. A copy of the replaced file is saved in `~/.local/share/rustling/reset-backups/`.

## Updates and data

To update the installed plugin after a release, run `omarchy plugin update community.rustling`. This pulls plugin code from its Git repository. If the release carries a newer Rustlings course, your workspace is updated to it the next time you open the popup, and your edited exercises and progress are kept. If Rustlings releases new CLI behavior, update the CLI with `cargo install rustlings --locked --force`.

The plugin stores your exercise files, Rustlings completion state, upstream cache, and reset backups under `~/.local/share/rustling/`. The selected exercise is kept in Omarchy's bar settings. Rustling has no separate settings file or in-plugin configuration page. Removing or updating the plugin does not delete the learner workspace.

To remove the plugin, run `omarchy plugin remove community.rustling`. The command removes the installed plugin folder and unloads it from the bar. Keep the data directory if you may reinstall; remove it separately only if you also want to discard your exercises and progress.

To test unreleased changes, `mise run dev` switches the installed plugin to the `dev` branch, pulls the latest commits, and restarts Omarchy shell; run it again after each merge. `mise run dev main` returns to the released version. Your exercises and progress are not affected. For development checkouts, `mise run refresh` reinstalls the plugin from the repository's default branch and restarts Omarchy shell. It refuses to discard local changes in the installed checkout. Local unpushed edits need a separate development workflow.

## What the plugin runs

Omarchy shell plugins are not sandboxed, so Rustling runs with your user permissions. It starts `python3 rustlings_wrapper.py`, which in turn runs this when you check an exercise:

- `cargo clippy --version` and `rustlings run <exercise>` when you check an exercise. A check, including the exercise program, is stopped after 120 seconds, or when it prints more than 1 MB.

Checking an exercise compiles and runs Rust code from your workspace, so you are trusting the Rustlings course bundled with the plugin and its dependencies. The bundled course is updated only through plugin releases, and `tools/sync_upstream.py` refuses updates that contain symlinks leading outside the course, a Cargo build script, or dependencies from anywhere but the crates.io registry. Cargo may download those dependencies on first use. Web links in hints open in your browser when clicked.

## Existing Rustling users

The previous custom daily projects under `~/Documents/Daily Rust/` and progress in `~/.local/share/rustling/progress.json` are **left intact**. They are not imported into Rustlings' different exercise set. Your new Rustlings work uses the separate workspace above. Keep the old project folders if you want to revisit that code.

## Contributing

Bug reports and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md).

## Development

The repository root is the Omarchy plugin folder. `BarWidget.qml` places the icon; `Panel.qml` provides the learning path and editor; `rustlings_wrapper.py` builds and refreshes the workspace and invokes the official CLI. `upstream/` is a pinned complete snapshot of the official exercise content. `RustSyntax.js` colors code in the editor.

Run checks:

```sh
mise run validate
python3 -m unittest discover -s tests
node tests/test_editor_source.cjs
node tests/test_rust_syntax.cjs
```

The validation task needs `qmllint` from Qt 6 Declarative and an installed Omarchy shell. It checks the manifest and both QML files with the shell imports resolved. Qt may still report warnings for properties supplied dynamically by the shell or a `Loader`; unresolved imports and types fail the task.

The GitHub App helper `tools/github_app.py` creates commits and pull requests under the dedicated `rustling-codex[bot]` identity. It reads its private configuration from outside this repository. Do not commit an App key or a personal token.

### Upstream exercise PRs

`python3 tools/sync_upstream.py` fetches the official Rustlings repository, validates its exercise catalog, Cargo bins, input files, and reference solutions, then refreshes `upstream/` only when course files change. It reports newly added and removed exercise IDs as JSON. Use `--source /path/to/rustlings` to inspect an existing checkout. The existing Rustling Codex schedule runs at 11:00, 17:00, and 20:00 Helsinki time and checks this script before other roadmap work. When it finds a change, it opens a review PR with the GitHub App identity and requests the configured maintainers as reviewers. The scheduled check requires this machine's Codex automation and GitHub App credentials to be available.
