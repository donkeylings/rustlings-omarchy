# Rustling roadmap

This is the development plan for the Omarchy plugin. Milestones are ordered by dependency, not by calendar date. A milestone is done when its acceptance criteria are met and the work is documented in a release note.

## Current state

Rustling has a top-bar widget, an offline daily challenge picker and learning path, five selectable levels, a built-in editor with syntax colors and line numbers, Cargo test output, and rust-analyzer completion. Passing tests record completion locally and offer the next unsolved puzzle; the path lists completed and upcoming work. The editor hides puzzle tests while keeping them available to the test runner. Every puzzle has a stable ID and learning metadata, and its goal appears in the popup. Foundations has ten lessons; Beginner has six, including an ownership and borrowing arc; Intermediate, Advanced, and Pro have five each, including errors, generic iterators, scoped threads, and ranking algorithms. The daily option still uses the calendar date, and the original daily rotations are preserved. Installed Git checkouts update through Omarchy's plugin command; symlinked plugin folders are rejected by its validator.

## 1. Make installation and updates dependable

- [x] Define the supported Omarchy and Quickshell versions and check a fresh install on each supported version. The supported baseline is Omarchy 4.5.0-3 with Quickshell 0.3.2; `tests/fresh_install_smoke.sh` uses the real installer in an isolated home and checks the offline puzzle flow.
- [x] Document the migration from earlier plugin IDs to `community.rustling` without losing the selected level or puzzle files.
- [x] Make update behavior predictable for both Git installs and linked development checkouts; show the active plugin version in the UI or diagnostics.
- [x] Keep the bar usable when Rust, rust-analyzer, or VS Code is absent, with a clear message for each missing optional tool.

**Done when:** a new user can install from Git, open a puzzle, edit, save, and update using the README alone; an existing user can migrate without losing work.

## 2. Build a learning path that progresses

- [x] Give every puzzle a stable ID and explicit topic, difficulty, prerequisites, and learning goal.
- [ ] Expand the four non-Foundations levels beyond their current three-challenge loops, covering Rust ownership, borrowing, collections, errors, traits, iterators, concurrency, and practical algorithms in a deliberate order. All four levels now have at least five learning-path puzzles, with new generic iterator and frequency-ranking work; they still need deeper coverage and progression.
- [x] Record completion per puzzle after a passing test run, and let users revisit completed puzzles.
- [x] Choose the next challenge from the user's progress and chosen level; keep a daily challenge option for users who prefer it.
- [x] Let users inspect their path and upcoming topics inside the plugin.

**Done when:** a learner can finish a puzzle, see what they learned, and receive a suitable next challenge without the same short rotation.

### Official Rustlings track

- [x] Play the first seven official compile-fix exercises offline in the built-in editor, with their original source and hints, a compile-and-run check, separate saved projects, and progress.
- [ ] Import the remaining standalone compile-and-run exercises from a pinned upstream release.
- [ ] Support exercises with inline tests and Clippy checks, then the asynchronous exercise with input files, before exposing the full upstream catalog.
- [ ] Add an upstream update check for the importer and document how exercise IDs and saved solutions survive a catalog refresh.

**Done when:** every supported Rustlings exercise can be solved and checked inside Rustling without changing the original exercise source.

## 3. Strengthen the in-bar editor

- [x] Add Rust syntax highlighting and line numbers that remain readable across Omarchy themes.
- [ ] Show rust-analyzer diagnostics at the relevant line and provide completion details without covering the code.
- [x] Preserve cursor position and unsaved edits across popup close, level changes, shell restarts, and failed saves. Edits that cannot be saved are kept as a draft in `~/.local/share/rustling/drafts.json` and restored on reopen; continuous typing is saved at least every 3 seconds, so a shell crash loses at most that much.
- [ ] Keep editor, analyzer, and test runner work bounded so a large file or stuck process cannot freeze the shell.

**Done when:** the editor is comfortable for a full small exercise and failures leave the user's source intact.

## 4. Prepare a contributor release

- [ ] Add a contribution guide for puzzles, translations, QML changes, and review expectations.
- [ ] Decide on a license before inviting external contributions.
- [ ] Automate manifest validation, puzzle catalog checks, script checks, and focused bridge tests in CI.
- [ ] Add screenshots or a short demo, a changelog, and a tagged release with installation instructions.

**Done when:** a colleague can install a tagged version and contribute a puzzle or fix through a documented process.

## Working rules

Keep existing dated projects readable when puzzle metadata changes. Preserve the user's source on any save or update failure. Treat code, compiler output, and analyzer responses as untrusted display text in the long-running shell. Add tests where they protect these behaviors or a new learning rule.
