# ai-utils

[![CI](https://github.com/rodvieirasilva/ai-utils/actions/workflows/ci.yml/badge.svg)](https://github.com/rodvieirasilva/ai-utils/actions/workflows/ci.yml)
[![Secret Scan (Gitleaks)](https://github.com/rodvieirasilva/ai-utils/actions/workflows/secrets.yml/badge.svg)](https://github.com/rodvieirasilva/ai-utils/actions/workflows/secrets.yml)

Personal collection of reusable AI utilities, agent instructions, prompts, skills, and helper scripts for coding agents and daily developer workflows.

## Repository Structure

```text
ai-utils/
├── AGENTS.md                 # Instructions and conventions for coding agents
├── mise.toml                 # Tooling and task runner (gitleaks, lint, test)
├── .gitleaks.toml            # Secret scanning configuration
├── instructions/             # Reusable system/agent instruction snippets and rules
├── prompts/                  # Curated prompt templates for code review, planning, and docs
├── skills/                   # Portable agent skills (SKILL.md packages)
├── scripts/                  # CLI helper scripts and automation utilities
└── .github/workflows/        # CI validation and Gitleaks secret scanning
```

## Quick Start

This repository uses [**mise**](https://mise.jdx.dev/) to manage tools and tasks:

```bash
# Install configured tools (gitleaks, etc.)
mise install

# Run all validation checks and secret scanning
mise run test

# Scan git history and workspace for leaked secrets
mise run secrets
```

## Security

Never commit API keys, tokens, `.env` files, or personal credentials. Every push and pull request is scanned with **Gitleaks** in GitHub Actions (`.github/workflows/secrets.yml`) and locally via `mise run secrets`.

## License

MIT
