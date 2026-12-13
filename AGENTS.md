# AGENTS.md

Guidelines for AI coding agents working in `ai-utils`.

## Purpose

`ai-utils` stores reusable AI agent instructions, prompt templates, portable skills (`SKILL.md`), and helper CLI scripts. Keep everything clean, modular, self-contained, and safe to share publicly.

## Layout & Conventions

- `instructions/` — Free-standing instruction snippets (currently empty; the engineering checklists now live in `skills/engineering-guides/`).
- `prompts/` — Parameterized prompt templates with clear inputs and expected outputs.
- `skills/<skill-name>/SKILL.md` — Portable agent skills with concise YAML frontmatter (`name`, `description`) and actionable steps. A skill may ship extra resource files next to `SKILL.md` (e.g. `skills/engineering-guides/*-checklist.md`).
- `scripts/` — Executable helper scripts (`chmod +x`, `set -euo pipefail` for Bash). Keep scripts small, documented, and POSIX/Bash-safe.

## Editing the Engineering Checklists

The checklists are resources of the `engineering-guides` skill (`skills/engineering-guides/`):

- One topic per file: `<topic>-checklist.md` or `<topic>-guide.md` (for example `backend-checklist.md`, `build-hygiene.md`).
- Keep them technology-agnostic and actionable: short imperative `- [ ]` bullets grouped in numbered `##` sections, with a short "How to use this guide" intro.
- No secrets, no machine-specific paths, no personal data - everything here is public.
- Add the file to the list in `README.md` and to the guide table in `skills/engineering-guides/SKILL.md` when you create it.
- Cross-link related instruction files instead of duplicating content.

## Quality & Security Rules

1. **No secrets ever:** Never commit API keys, OAuth client secrets, tokens, `.env` files, or personal credentials. Use environment variables or local untracked files (`.env`, `.credentials`).
2. **This repository is public - no personal material:** Never paste content from private sources (chat history, message vault exports, session logs, e-mails). That includes verbatim personal messages, colleague or family names, employers' internal group or project names, phone numbers, chat ids, private e-mail addresses, and anything a person would not want published. Describe the idea in general terms instead - for example a skill's style section lists traits (warm, candid, measurement-driven) with generic examples, not the real quotes that inspired them. When in doubt, paraphrase or leave it out and ask.
3. **Validate before committing:** Run `mise run test` (syntax checks, JSON/YAML validation, and `gitleaks`) before every commit.
4. **Keep docs in sync:** Update `README.md` when adding new top-level directories, scripts, or workflows.
5. **Minimal dependencies:** Prefer standard CLI tools (`bash`, `python3`, `jq`) and declare any extra tools in `mise.toml`.

## Commands (`mise`)

- `mise run lint` — Validate shell scripts (`bash -n` / `shellcheck` if installed) and JSON files.
- `mise run secrets` — Run Gitleaks across git history and workspace (`gitleaks git --no-banner --redact`).
- `mise run test` — Run `lint` and `secrets`.
