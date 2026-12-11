# AGENTS.md

Guidelines for AI coding agents working in `ai-utils`.

## Purpose

`ai-utils` stores reusable AI agent instructions, prompt templates, portable skills (`SKILL.md`), and helper CLI scripts. Keep everything clean, modular, self-contained, and safe to share publicly.

## Layout & Conventions

- `instructions/` — Reusable Markdown instruction files and rule snippets.
- `prompts/` — Parameterized prompt templates with clear inputs and expected outputs.
- `skills/<skill-name>/SKILL.md` — Portable agent skills with concise YAML frontmatter (`name`, `description`) and actionable steps.
- `scripts/` — Executable helper scripts (`chmod +x`, `set -euo pipefail` for Bash). Keep scripts small, documented, and POSIX/Bash-safe.

## Rust build hygiene

Rust `target/` directories grow fast (tens of GB on real projects). For every Rust project:

- set `CARGO_INCREMENTAL=0`
- set `debug = 0` for the dev and release profiles (or rely on the global `~/.cargo/config.toml`, which does both)
- run `cargo clean` (or `cargo sweep`) on old projects when disk fills up

## Quality & Security Rules

1. **No secrets ever:** Never commit API keys, OAuth client secrets, tokens, `.env` files, or personal credentials. Use environment variables or local untracked files (`.env`, `.credentials`).
2. **Validate before committing:** Run `mise run test` (syntax checks, JSON/YAML validation, and `gitleaks`) before every commit.
3. **Keep docs in sync:** Update `README.md` when adding new top-level directories, scripts, or workflows.
4. **Minimal dependencies:** Prefer standard CLI tools (`bash`, `python3`, `jq`) and declare any extra tools in `mise.toml`.

## Commands (`mise`)

- `mise run lint` — Validate shell scripts (`bash -n` / `shellcheck` if installed) and JSON files.
- `mise run secrets` — Run Gitleaks across git history and workspace (`gitleaks git --no-banner --redact`).
- `mise run test` — Run `lint` and `secrets`.
