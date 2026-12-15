# Changelog

## 2.2.2 — unreleased

### Security
- A check now ends at its deadline even when a program it started keeps the output pipe open, and every program the check started is stopped when it ends.

## 2.2.1 — 2026-12-14

### Security
- The plugin no longer downloads Rustlings course code while you use it. The course is pinned to the reviewed snapshot in `upstream/`, and new revisions arrive only with plugin releases.
- Exercise and compiler output is capped at 1 MB. A check that prints more is stopped.

### Changed
- The comparison view for exercises with upstream changes reads the bundled snapshot.

## 2.2.0 — 2026-12-11

First public release.

### Added
- Auto-indentation, including Tab and Shift+Tab on selected lines.
- Compiler errors, warnings, and test panics highlighted in the editor; click a message to jump to its line.
- Exercise reset with a preview and a backup of your code, and confirmation before showing a reference solution.
- A tiled editor window with wrapped task notes.
- A read-only view of an exercise's tests, and expandable compiler output.
- Marking and comparison of exercises that changed upstream after you edited them.

### Fixed
- Exercises with a TODO inside their tests can now be solved in the editor.
- Reset recovers when an update was interrupted.
- A timed-out check no longer leaves the exercise program running.
- Course updates work with the current Rustlings metadata layout.
- A missing Clippy is reported before a check runs.
- Links in hints open correctly, and **Next exercise** appears on the first exercise.

### Security
- Course updates are refused if they add a Cargo build script, use dependencies outside crates.io, or contain symlinks leaving the course.
