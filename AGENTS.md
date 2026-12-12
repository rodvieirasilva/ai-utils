# AGENTS.md

Guidelines for AI coding agents working in `ai-utils`.

## Purpose

`ai-utils` stores reusable AI agent instructions, prompt templates, portable skills (`SKILL.md`), and helper CLI scripts. Keep everything clean, modular, self-contained, and safe to share publicly.

## Layout & Conventions

- `instructions/` — Reusable, technology-agnostic engineering guides and checklists, one concern per file (see below).
- `prompts/` — Parameterized prompt templates with clear inputs and expected outputs.
- `skills/<skill-name>/SKILL.md` — Portable agent skills with concise YAML frontmatter (`name`, `description`) and actionable steps.
- `scripts/` — Executable helper scripts (`chmod +x`, `set -euo pipefail` for Bash). Keep scripts small, documented, and POSIX/Bash-safe.

## Editing `instructions/`

- One topic per file: `<topic>-checklist.md` or `<topic>-guide.md` (for example `backend-checklist.md`, `build-hygiene.md`).
- Keep them technology-agnostic and actionable: short imperative `- [ ]` bullets grouped in numbered `##` sections, with a short "How to use this guide" intro.
- No secrets, no machine-specific paths, no personal data - everything here is public.
- Add the file to the list in `README.md` when you create it.
- Cross-link related instruction files instead of duplicating content.

## Quality & Security Rules

1. **No secrets ever:** Never commit API keys, OAuth client secrets, tokens, `.env` files, or personal credentials. Use environment variables or local untracked files (`.env`, `.credentials`).
2. **Validate before committing:** Run `mise run test` (syntax checks, JSON/YAML validation, and `gitleaks`) before every commit.
3. **Keep docs in sync:** Update `README.md` when adding new top-level directories, scripts, or workflows.
4. **Minimal dependencies:** Prefer standard CLI tools (`bash`, `python3`, `jq`) and declare any extra tools in `mise.toml`.

## Commands (`mise`)

- `mise run lint` — Validate shell scripts (`bash -n` / `shellcheck` if installed) and JSON files.
- `mise run secrets` — Run Gitleaks across git history and workspace (`gitleaks git --no-banner --redact`).
- `mise run test` — Run `lint` and `secrets`.
