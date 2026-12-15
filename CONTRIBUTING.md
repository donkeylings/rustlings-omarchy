# Contributing to Rustling

Bug reports, fixes, and improvements are welcome.

> **Open pull requests against `dev`, not `main`.** `main` holds only released versions, because Omarchy installs plugins from it. Fixes collect on `dev` and reach `main` together in the next release.

## Before you start

- Search the [open issues](https://github.com/donkeylings/rustlings-omarchy/issues) first. For anything larger than a small fix, open an issue and agree on the approach before writing code.
- Report security problems privately, as described in [SECURITY.md](SECURITY.md).
- Problems with the exercises, hints, or solutions themselves belong in [Rustlings](https://github.com/rust-lang/rustlings). `upstream/` is a copy of it and changes only through `tools/sync_upstream.py`, so please don't edit it by hand.

## Making a change

1. Fork the repository and create a branch from `dev`.
2. Make a focused change. Add or update a test when behavior changes, and update the README if what users see changes.
3. Run the tests:

   ```sh
   python3 -m unittest discover -s tests
   for test in tests/*.cjs; do node "$test"; done
   ```

4. If you changed QML or `manifest.json`, also run `mise run validate` on Omarchy.
5. Open a pull request against `dev`. Write `Fixes #123` in the description; the linked issue closes when the release reaches `main`.

A maintainer reviews every pull request. Rustling runs unsandboxed in the Omarchy shell and users update from `main`, so expect close attention to new commands, network access, and anything that touches learner files.

## Things to keep in mind

- Never lose a learner's edits or progress.
- The `.js` files run in Qt's JavaScript engine, which lacks some methods Node has, such as `trimEnd`. Passing Node tests do not prove the code works in the panel.
- To try `rustlings_wrapper.py` without touching your own exercises, set `RUSTLING_DATA_DIR` to an empty folder.
- To try your change in the bar, push it to your fork's default branch, then run `omarchy plugin remove community.rustling` and `omarchy plugin add <your fork URL> --enable`. Your exercises are kept.

## Releases

Maintainers release by merging `dev` into `main` with a dated changelog entry and version bump, tagging the merge commit, and asking the Omarchy plugin marketplace to verify that exact commit.

By contributing, you agree that your work is released under the [MIT license](LICENSE).
