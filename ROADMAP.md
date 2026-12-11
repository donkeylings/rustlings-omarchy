# Rustling roadmap

Rustling is a wrapper for the [official Rustlings](https://github.com/rust-lang/rustlings) course. The former custom daily puzzle and level roadmap has been retired.

## Shipped foundation

- [x] Bundle the complete upstream v6.5.0 exercise path, hints, and reference solutions with its MIT license.
- [x] Use the Rustlings CLI for exercise checks and completion state.
- [x] Edit official exercise files in the bar, keeping Rustlings test modules out of the editor view.
- [x] Refresh exercise content from the official repository at most once daily, retaining learner edits and offline access.
- [x] Keep the former daily projects untouched during migration.
- [x] Validate upstream snapshots and open a review PR through the Rustling Codex schedule when course files change.

## Marketplace release path

Follow the [Omarchy development guide](https://plugins.omarchy.org/develop.html) and [publishing guide](https://plugins.omarchy.org/publish.html) when completing these gates. The marketplace validates listings, so the repository maintainers must review the plugin's code, downloaded assets, commands, and dependencies before submission.

### 1. Prepare a public, licensed repository

- [x] License Rustling's own QML, Python, JavaScript, and scripts under MIT with a root `LICENSE` and manifest field. Keep the bundled Rustlings MIT notice in `upstream/LICENSE` and its attribution separate.
- [x] Audit the current tree, reachable Git history, discussions, and bundled assets for release exposure; record findings in [docs/release-audit.md](docs/release-audit.md).
- [x] Decide how to handle historical personal identifiers: publish the history as it is, keeping contributor credit (2026-12-11).
- [x] Make `donkeylings/rustlings-omarchy` public (2026-12-11).
- [x] Keep the installed `community.rustling` ID as the permanent plugin ID and finalize the repository owner as marketplace author, descriptions, and Development category in `manifest.json`.
- [x] Set the release version in `manifest.json` alongside release notes and the tested tag in packaging gate 3.

### 2. Validate on a clean Omarchy install

- [x] Keep a root manifest with `kinds: ["bar-widget"]` and `entryPoints.barWidget: "BarWidget.qml"`; `Panel.qml` is loaded by that widget. `omarchy plugin validate .` passes on the current checkout.
- [x] Validate both QML entry files against the installed Omarchy shell with `mise run validate`. Its temporary `qs` import mapping resolves shell modules; import, type-resolution, and inheritance failures are errors. Qt still reports dynamic-property warnings for shell and loader objects.
- [x] Add and run a fresh-install smoke test on a supported Omarchy release: install from the public Git URL, enable the bar icon, open a Rustlings exercise, edit and run it, update the plugin, and confirm learner files and progress survive. Steps and results: [docs/smoke-test.md](docs/smoke-test.md).
- [x] Exercise the shell lifecycle from the development guide: click and Escape, `omarchy-shell shell summon` and `hide`, disable and re-enable, restart, and remove. Verify the bar remains healthy and removal leaves a clear path to reinstall.
- [x] Review the plugin's user-permission commands and fixed HTTPS update source. Check timeouts, validation of upstream content, failed-network behavior, and preservation of learner edits. The plugin runs inside Omarchy's unsandboxed shell.

### 3. Package the release

- [x] Document public prerequisites, install, solve flow, updates, configuration, removal, data location, and upstream attribution in the README.
- [ ] Confirm the public install and update examples on a fresh user account after the repository becomes public.
<<<<<<< Updated upstream
- [x] Review the release diff, bump the manifest version, record release notes, and tag the tested commit. A tag is a project release practice; the marketplace guide submits the repository's current commit. Released as `v2.2.0`; see [CHANGELOG.md](CHANGELOG.md).
- [ ] Optionally add a `preview.png` showing the bar widget and editor. The marketplace accepts a listing without a preview.
=======
- [ ] Review the release diff, bump the manifest version, record release notes, and tag the tested commit. A tag is a project release practice; the marketplace guide submits the repository's current commit.
- [x] Optionally add a `preview.png` showing the bar widget and editor. The marketplace accepts a listing without a preview.
>>>>>>> Stashed changes

### 4. Submit and verify the listing

- [ ] Use the [marketplace submission issue form](https://github.com/omacom/omarchy-plugin-marketplace/issues/new?template=submit-plugin.yml) with the public repository URL, category, and tags. The marketplace's automated validation checks the current commit before maintainer approval.
- [ ] Respond to validation or maintainer feedback, then verify the approved listing and a fresh installation from its published link.

Release is ready to submit only when every required item in gates 1–3 is complete. Keep optional preview work separate from that decision.

## Product work

These improvements can continue alongside release preparation; they are not prerequisites for the first marketplace listing unless testing reveals a release-blocking defect.

- [x] Keep upstream update conflicts visible across checks and let learners compare an edited exercise with its newer upstream version in Solve mode.
- [x] Add a reset action for individual exercises, matching `rustlings reset`, with a preview of the file to be replaced.
- [x] Improve multiline indentation and show compiler diagnostics at the relevant line.
- [ ] Check compatibility with newer Rustlings CLI versions and upstream metadata; surface failures in the popup.
- [ ] Move upstream monitoring to a GitHub-hosted workflow if local Codex scheduling becomes unreliable or maintainers want checks while this machine is offline.
