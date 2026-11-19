# Rustling roadmap

Rustling is a wrapper for the [official Rustlings](https://github.com/rust-lang/rustlings) course. The former custom daily puzzle and level roadmap has been retired.

## Current release

- [x] Bundle the complete upstream v6.5.0 exercise path, hints, and reference solutions with its MIT license.
- [x] Use the Rustlings CLI for exercise checks and completion state.
- [x] Edit official exercise files in the bar, keeping Rustlings test modules out of the editor view.
- [x] Refresh exercise content from the official repository at most once daily, retaining learner edits and offline access.
- [x] Keep the former daily projects untouched during migration.

## Next work

- [ ] Show an explicit update conflict list and let learners compare their edited exercise with the newer upstream version.
- [ ] Add a reset action for individual exercises, matching `rustlings reset`, with a preview of the file to be replaced.
- [ ] Improve the mini editor's multiline indentation and show compiler diagnostics at the relevant line for Rustlings files.
- [ ] Add a compatibility check for newer Rustlings CLI versions and upstream metadata changes; surface failures in the popup.
- [x] Validate upstream snapshots and open a review PR through the Rustling Codex schedule when course files change.
- [ ] Move upstream monitoring to a GitHub-hosted workflow if the local Codex schedule becomes unreliable or maintainers want checks while this machine is offline.
- [ ] Add a fresh install smoke test covering the complete Rustlings path on a supported Omarchy release.

New roadmap items should improve the Rustlings wrapper or its compatibility with upstream. Exercise authorship, course order, hints, and solutions belong to the upstream Rustlings project.
