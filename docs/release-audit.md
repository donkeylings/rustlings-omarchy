# Public release audit

Audit date: 2026-11-19. Repository state: private. Main commit reviewed: `69b8970`.

## Scope and method

- Reviewed the 245 tracked files on main, including 225 files in the bundled Rustlings snapshot. The snapshot retains its own MIT notice in `upstream/LICENSE`; Rustling's code has a separate root `LICENSE`.
- Fetched the repository's remote branches, tags, and pull request heads, then scanned 436 reachable Git blobs and commit messages for private-key headers, common GitHub/AWS/Slack/OpenAI token formats, credential-bearing URLs, absolute home paths, and the former personal username. Also reviewed current and historical filenames for credential, key, environment, database, and binary asset extensions.
- Checked pull request descriptions, issue comments, review comments, and review bodies available through the GitHub App. Checked commit author and committer metadata separately.
- This is a pattern-based audit. It cannot prove that every possible credential or third-party licensing issue is absent.

## Findings

- No credential payload, sensitive filename, absolute home path, or bundled binary asset was found by these checks. The current tracked files have no former personal-username reference.
- Older revisions of `BarWidget.qml`, `Panel.qml`, `README.md`, and `manifest.json` contain the former personal username. One pull request description and three commit messages also contain it. These historical references would remain visible after making the repository public.
- Reachable commits contain three distinct non-noreply author email addresses and four distinct non-noreply committer email addresses. Those addresses are part of Git metadata and would become public with the history. This report intentionally does not repeat their values.
- The bundled exercise and solution content comes from the official Rustlings snapshot. Its original copyright notice is preserved in `upstream/LICENSE`, separately from Rustling's own MIT notice. No font, image, or other binary asset is bundled.

## Decision

Decided 2026-12-11: publish the history as it is. Rewriting it or starting a fresh repository would lose history and contributor credit, and a rewrite in place would leave the old commits reachable through pull requests. The historical usernames and commit email metadata above will become public.

## Rescan before publication

Date: 2026-12-11. Repository state: private. Main commit reviewed: `5a515b5`.

- Scanned all 100 commits and 485 blobs reachable from every branch and pull request head, with 247 tracked files on main (225 in the bundled snapshot).
- Found no private-key header, common GitHub, AWS, Slack, or `sk-` token format, credential-bearing URL, or absolute home path. Found no historical filename for a credential, key, environment, database, or binary file.
- Commit metadata contains three distinct non-noreply email addresses. Current files on main do not contain the former personal username.
- Pull request descriptions and comments were not rechecked; the 2026-11-19 review of them does not cover later ones.
