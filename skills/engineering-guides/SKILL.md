---
name: engineering-guides
description: Find and apply the ai-utils engineering checklists (frontend, backend, CLI, TUI, desktop, mobile, Bash scripting, observability, build hygiene) when starting, auditing, or modernizing a project. Use when scaffolding a new app or service, writing or reviewing shell scripts, or deciding which checklist applies.
---

# Engineering guides

Reusable, technology-agnostic checklists for building and auditing software.
Each guide is a Markdown file next to this one, written as numbered sections of
`- [ ]` items, with a "How to use this guide" intro.

## Pick the guide

| The project is... | Guide |
| :--- | :--- |
| A web UI, SPA, or frontend | `frontend-checklist.md` |
| An API, service, or server | `backend-checklist.md` |
| A command-line tool | `cli-checklist.md` |
| A shell script, installer, or automation | `bash-checklist.md` |
| A terminal UI | `tui-checklist.md` |
| A native desktop app (Qt, Electron, Tauri...) | `desktop-app-checklist.md` |
| A phone/tablet app (Android, iOS, Flutter...) | `mobile-app-checklist.md` |
| Any project that ships logs, metrics, traces or analytics | `observability-checklist.md` |
| Any project that builds a lot | `build-hygiene.md` |

Several guides often apply together - for example a mobile app also uses
`backend-checklist.md` for its server and `build-hygiene.md` for disk space.
Read every relevant file; don't stop at the first match.

## How to work through a guide

1. **Find the files.** They live in the same directory as this `SKILL.md`
   (`skills/engineering-guides/` in the ai-utils repo, or the installed skill
   directory). `ls` it if unsure what is available.
2. **New project:** walk the sections in order during setup, and satisfy each
   item as you scaffold (architecture, UX, assets, resilience, testing,
   release, tooling). Don't defer release/testing items to "later".
3. **Existing project:** audit item by item. For each unchecked item, decide:
   fix now, create a tracked issue, or explicitly accept the risk with a
   one-line reason. Never silently skip.
4. **Report.** Group findings by section, mark each item done / gap /
   accepted, and propose the smallest change that closes a gap.
5. **Keep the guides generic.** They apply to any stack; translate each item
   into the framework in use (e.g. "WorkManager on Android" becomes the
   platform scheduler equivalent).

## Rules

- Follow the repository conventions in `AGENTS.md` (no secrets, run
  `mise run test` before committing in ai-utils).
- When a project already has a convention that conflicts with a checklist
  item, follow the project and note the deviation.
