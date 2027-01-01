# ai-utils

[![CI](https://github.com/rodvieirasilva/ai-utils/actions/workflows/ci.yml/badge.svg)](https://github.com/rodvieirasilva/ai-utils/actions/workflows/ci.yml)
[![Secret Scan (Gitleaks)](https://github.com/rodvieirasilva/ai-utils/actions/workflows/secrets.yml/badge.svg)](https://github.com/rodvieirasilva/ai-utils/actions/workflows/secrets.yml)

Personal collection of reusable AI utilities, agent instructions, prompts, skills, and helper scripts for coding agents and daily developer workflows.

- **Project Page:** [rodvieirasilva.github.io/projects-ai-utils.html](https://rodvieirasilva.github.io/projects-ai-utils.html)
- **Blog Post:** [Building ai-utils: Technology-Agnostic Engineering Checklists for AI Coding Agents](https://rodvieirasilva.github.io/posts-ai-utils-engineering-checklists.html) ([PT-BR](https://rodvieirasilva.github.io/posts-ai-utils-checklists-de-engenharia.html))

## Skills (`skills/`)

Portable `SKILL.md` packages for coding agents:

- [engineering-guides](skills/engineering-guides/SKILL.md) - technology-agnostic checklists for scaffolding and auditing projects:
  - [Frontend Checklist](skills/engineering-guides/frontend-checklist.md)
  - [Backend Checklist](skills/engineering-guides/backend-checklist.md)
  - [CLI Checklist](skills/engineering-guides/cli-checklist.md)
  - [Bash Scripting Checklist](skills/engineering-guides/bash-checklist.md)
  - [TUI Checklist](skills/engineering-guides/tui-checklist.md)
  - [Desktop App Checklist](skills/engineering-guides/desktop-app-checklist.md)
  - [Mobile App Checklist](skills/engineering-guides/mobile-app-checklist.md)
  - [Observability Checklist](skills/engineering-guides/observability-checklist.md)
  - [Build & Disk Hygiene Guide](skills/engineering-guides/build-hygiene.md)
- [blog-writer](skills/blog-writer/SKILL.md) - write posts and project pages for the rodvieirasilva.github.io blog (history-teller posts, seller-style project pages, cross-linking, visuals, EN + PT-BR)
- [Telegram MCP](skills/telegram-mcp/SKILL.md) - set up a Telegram MCP server and connect it to OpenCode and Antigravity
- [waxum](skills/waxum/SKILL.md) - use the waxum WhatsApp API gateway (sessions, messages, webhooks)
- [motog8power](skills/motog8power/SKILL.md) - operate and debug the Moto G8 Power homelab phone: `.local.arpa` + Tailscale Caddy routes, process-compose dependencies/readiness, PicoClaw/Waxum bridge, and SSH offload to Asus

Install every skill into the local agent tools with `./scripts/install-skills.sh`.

## Repository Structure

```text
ai-utils/
├── AGENTS.md                 # Instructions and conventions for coding agents
├── mise.toml                 # Tooling and task runner (gitleaks, lint, test)
├── .gitleaks.toml            # Secret scanning configuration
├── assets/                   # Project icon and static assets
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
