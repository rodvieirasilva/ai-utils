# Build & Disk Hygiene Guide

Technology-agnostic reminders for keeping build artifacts, caches and downloaded tools from eating the machine.

> **How to use this guide**
> - **New project:** set the basics (gitignore, log location, build dirs) during setup.
> - **Existing project:** use the checkboxes to audit what is wasting disk - `target/`, `node_modules/`, caches, old toolchains, temp downloads.

---

## 1. Rust

- [ ] Set `CARGO_INCREMENTAL=0` (huge incremental-cache savings).
- [ ] Set `debug = 0` for the `dev` and `release` profiles (or rely on a global `~/.cargo/config.toml` doing both).
- [ ] Run `cargo clean` (or `cargo sweep`) on projects you are not actively building.
- [ ] Keep cross-build target dirs out of the source tree (e.g. `.build/<name>`) and gitignore them.

## 2. Every Project

- [ ] `.gitignore` covers build outputs: `target/`, `node_modules/`, `.venv/`, `dist/`, `.build/`.
- [ ] Logs go to `.build/logs/`, never to `/tmp` - it is tmpfs (RAM) on many systems.
- [ ] Run `du -sh */ | sort -h` when disk fills - the biggest offenders are usually build dirs, caches and old downloads.
- [ ] Keep one source of truth for vendored binaries/deps; delete superseded copies and extracted tarballs.

## 3. Machine-Wide

- [ ] Remove tools you no longer use from `mise.toml` and run `mise prune --yes`.
- [ ] Check caches: `~/.cache`, `~/.cargo`, `~/.npm`, `~/.yarn`, package manager caches.
- [ ] Empty the Trash and old temp directories.
- [ ] A tool needed for only one build step should be documented and removed afterwards, not kept forever.
