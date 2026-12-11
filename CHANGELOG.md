# Changelog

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
