# Install and lifecycle smoke test

Run before each release. Removing the plugin keeps exercises and progress but forgets the selected exercise, so back up `~/.local/share/rustling/` and `~/.config/omarchy/shell.json` first.

## Steps

1. `omarchy plugin update community.rustling` from an older copy; learner files stay unchanged.
2. `omarchy plugin remove community.rustling`; the bar icon disappears and `~/.local/share/rustling/` remains.
3. `omarchy plugin add https://github.com/donkeylings/rustlings-omarchy.git --enable`, then `omarchy restart shell`.
4. `omarchy-shell shell summon community.rustling` and `omarchy-shell shell hide community.rustling`.
5. `omarchy plugin disable community.rustling`, `omarchy plugin enable community.rustling`, and restart the shell. Check the shell log for plugin errors.
6. In the bar: click the icon and press Escape; open an exercise with **Solve**, edit it, and **Run** it; try **Open window** and **Use popup**.
7. With `RUSTLING_DATA_DIR` set to an empty folder, run the installed `rustlings_wrapper.py ensure`, then fail, fix, and pass an exercise with `run`.

## Results

2026-12-11, Omarchy 4.6.1, commit `b8351a8`: all steps passed. This used an existing user account; the new-user setup in step 7 covered the wrapper, not the popup.
