# Security policy

Rustling runs unsandboxed in the Omarchy shell with your user permissions, so security reports are taken seriously.

## Reporting a vulnerability

Please do not open a public issue. Use **Report a vulnerability** on the repository's [Security page](https://github.com/donkeylings/rustlings-omarchy/security) to send a private report. Include what an attacker needs, what they gain, and steps to reproduce it.

## Supported versions

Fixes are made on `main`, which `omarchy plugin update community.rustling` installs.

## Scope

Checking an exercise compiles and runs Rust code from your workspace, including code from the official Rustlings repository and its dependencies. See "What the plugin runs" in the [README](README.md). Problems in Rustlings itself should go to [that project](https://github.com/rust-lang/rustlings).
