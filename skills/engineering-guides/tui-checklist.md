# TUI (Terminal UI) Engineering Guide & Checklist

Technology-agnostic standards and reminders for **creating new Terminal User Interface (TUI) applications** and **auditing or modernizing existing ones**.

> **How to use this guide**
> - **New project:** Walk through each section during initial setup so responsive layouts, keyboard ergonomics, terminal safety, testing, CI, and release traceability are built in from day one.
> - **Existing project:** Use the checkboxes to audit gaps, modernize UX/architecture, and verify production readiness.

---

## 1. Architecture & Code Organization

### Split Service / Business Rules from TUI Rendering
- [ ] Separate domain logic, async I/O, state reducers/machines, and backend/OS adapters from TUI views and rendering code (e.g., Elm / MVU / clean state architecture).
- [ ] Views/widgets should render from immutable or well-defined state and emit intents/messages; business rules must live in plain, headless modules.
- [ ] Ensure business rules and state transitions can be unit-tested without opening a PTY or terminal driver.

### Avoid Large Files
- [ ] Keep files small, cohesive, and single-purpose; split files proactively when they grow hard to scan (as a rule of thumb, review anything over ~200–300 lines).
- [ ] Split screens/views, reusable widgets, keymap definitions, themes, state updates, and background workers into dedicated modules.

### Avoid Long Inline Strings
- [ ] Never embed large help screens, ASCII banners, templates, themes, or sample payloads as long inline strings in source code.
- [ ] Store long content in external files (`.md`, `.txt`, `.toml`, `.json`, etc.) and embed or load them as-is.

### Parameterize Configurable Constants
- [ ] For any constant that can reasonably act as an optional parameter (refresh/tick rates, timeouts, page sizes, keybindings, theme name, log level, paths, API endpoints), expose it via **config files, CLI flags, or environment variables** with sensible defaults.
- [ ] Follow standard config/data/cache paths (XDG Base Directory on Linux/macOS, AppData on Windows) and document all config options and env vars.

### Design System & Reusable Widgets
- [ ] Define a consistent **TUI design system** with semantic color/style tokens (accent, muted, focus, selection, success, warning, error, border styles).
- [ ] Build composable, reusable **widgets/components** (lists, tables, modals, tabs, command palette, status bar, toast notifications) with clear focus, disabled, loading, empty, and error states.

---

## 2. Terminal UX, Layout & Accessibility

### Keyboard-First Navigation & Discoverability
- [ ] Make every feature 100% usable with the keyboard alone (consistent navigation keys such as arrow keys + Vim/Emacs conventions, `Tab`/`Shift+Tab`, `Enter`, `Esc`, `q`).
- [ ] Provide a persistent footer hint bar for the most common actions and an instant help overlay (e.g., `?`) listing all keybindings.
- [ ] Clearly highlight the active/focused pane or widget at all times.
- [ ] Support optional mouse interactions (click, scroll) as an enhancement, never as a requirement.

### Responsive Terminal Sizing
- [ ] Handle terminal resize events (`SIGWINCH`) dynamically without crashes, clipping, or broken borders.
- [ ] Adapt layouts gracefully across terminal sizes—from compact `80×24` panes and split tmux windows to ultra-wide monitors—showing a clean "terminal too small" message below the minimum usable size.

### Themes, Dark/Light Mode & Terminal Compatibility
- [ ] Support **dark** and **light** terminal backgrounds (and automatic/ANSI palette inheritance) via semantic style tokens rather than hardcoded RGB values that clash with the user's terminal.
- [ ] Respect `NO_COLOR`, `COLORTERM`, and degraded color capabilities (TrueColor → 256-color → ANSI-16 → monochrome).
- [ ] Handle Unicode, wide/CJK characters, and Nerd Font icons gracefully, providing a clean **ASCII/plain-Unicode fallback** when icon fonts are unavailable.

### Localization (i18n / l10n)
- [ ] Externalize user-facing labels, help text, and messages into locale files when multi-language support is needed, and measure rendered cell widths properly (`wcwidth`/grapheme width) rather than byte length.

---

## 3. Terminal Safety, Resilience & Logging

### Safe Terminal Lifecycle
- [ ] Always restore terminal state (exit alternate screen, re-enable cursor, disable raw mode and mouse capture) cleanly on normal exit, `SIGINT`/`SIGTERM`, and **unhandled panics/exceptions**.
- [ ] Keep all network, filesystem, and heavy compute work non-blocking/asynchronous so the UI remains responsive, with cancelable tasks and clear loading states.
- [ ] If the TUI persists data in a database (e.g., local SQLite or remote DB), manage all schema changes via versioned, repeatable, and reversible **migrations** tested on both fresh and upgraded databases.
- [ ] Minimize unnecessary redraws to prevent flicker and high CPU usage while idle.

### Structured Logging & Log Levels
- [ ] Never write raw logs to `stdout`/`stderr` while the TUI owns the screen (it corrupts rendering).
- [ ] Route all diagnostics through a centralized logger writing to a **log file** (e.g., `--log-file` or default cache/log path) with configurable **log levels** (`silent`, `error`, `warn`, `info`, `debug`, `trace`) via `--log-level` / `LOG_LEVEL`. In `debug` mode, include useful diagnostics where applicable (e.g., key events, render timings, API calls, or DB query plans/`EXPLAIN`).
- [ ] Scrub secrets, tokens, and PII from logs automatically, and ensure zero unexpected warnings, panics, or `stderr` leaks during normal runs.

### MDC & Correlation Context
- [ ] Attach ambient session context to every log line via an MDC-style context: `session_id`, `screen`/`view`, focused `widget`, `request_id`, `trace_id`, and `user_id`/`account_id` when the app talks to a backend.
- [ ] Set and restore the context around each event/tick handler, and snapshot it into async tasks so background work stays attributable.
- [ ] Include the context in panic hooks and crash reports, not just in log lines.
- [ ] Expose a debug overlay (`debug` mode) with the same fields plus render time, queue depth and memory - it is the TUI's version of a metrics dashboard.
- [ ] Keep the context redacted (no message content, tokens or paths with personal data).

---

## 4. Assets, Media & Discoverability

### Project Icon & Visual Demos
- [ ] Include a standard project icon PNG (e.g., `assets/icon.png`) so developer tools and IDEs can auto-detect the repository icon.
- [ ] Include an automated script or `mise` task to capture reproducible **terminal screenshots and demo GIFs** (e.g., via `vhs` or `asciinema` + `agg`) in both light and dark themes for `README.md` and release notes.

### Headless Companion Mode & AI Readiness (Skill / MCP Setup)
- [ ] Where practical, expose non-interactive companion CLI flags (`-o`/`--output json`, `--version`, `--help`) or an optional MCP mode (`<app> mcp`) backed by the same headless service layer so scripts and MCP-capable agents can automate core workflows without driving the interactive TUI.
- [ ] **Agent skill setup (`SKILL.md`):** Ship a portable `SKILL.md` explaining how AI agents can inspect, configure, or automate the tool's non-interactive commands/APIs (flags, JSON schemas, config paths, exit codes) for clients that use skills instead of MCP.

---

## 5. Testing Strategy & Complete Test Catalog

### Core Test Pyramid & Coverage (≥ 80% Minimum)
- [ ] **Unit tests:** Fast, isolated tests for domain/service logic, state reducers, keybinding dispatch, and width/layout calculations.
- [ ] **Component / Widget tests:** Render widgets into an in-memory virtual terminal buffer and assert layout, text, styles, focus, and truncation.
- [ ] **Integration & PTY E2E tests:** Run the TUI in a real or virtual PTY, send keystrokes/resize events, and verify rendered frames, clean exit, terminal restoration, and zero unexpected error logs.
- [ ] **Coverage threshold (≥ 80%):** Enforce a minimum **80% code coverage** threshold (lines, statements, branches, and functions) in the test runner and CI.

### Enumeration of All Achievable TUI Test Types

| Test Type | What It Verifies | Typical Scope / Trigger |
| :--- | :--- | :--- |
| **Static Analysis, Formatting & Duplication** | Syntax, lint rules, formatting, strict types, dead code, code duplication | Every save & CI |
| **Unit Tests** | Domain logic, state machines/reducers, config resolution, cell-width math | Every commit & CI |
| **Widget / Render Buffer Tests** | Individual widget rendering, states, truncation, ASCII fallback | Every commit & CI |
| **Integration Tests** | Event loop + state + mocked async services/storage | Every PR & CI |
| **PTY / Headless Terminal E2E Tests** | Real keystroke flows, startup/exit, clean terminal restoration, clean logs | Every PR & CI |
| **Snapshot / Frame Diff Tests** | Visual frame stability across multiple terminal sizes (`80×24`, `120×40`) | Every PR & CI |
| **Resize & Stress Tests** | Rapid `SIGWINCH` resizes, huge lists/tables, rapid key input without freeze | PR / pre-release |
| **Terminal Emulator Compatibility** | Behavior across Alacritty, Kitty, Ghostty, WezTerm, iTerm2, tmux, SSH | Pre-release |
| **Theme, Contrast & `NO_COLOR` Tests** | Readability on light/dark terminals, 16-color/monochrome, ASCII mode | Pre-release |
| **Performance & Idle CPU Tests** | Frame render time, memory usage, near-zero CPU when idle | Pre-release |
| **Security & Secret Scanning** | Safe subprocess calls, no secret leaks in logs, dependency audit, Gitleaks | Every commit & CI |
| **Mutation Tests** | Test suite quality against injected code mutations | Periodic / critical logic |

---

## 6. Build, Release & Traceability

### Optimized Release Build & Self-Update
- [ ] Produce optimized, stripped release binaries without test-only code or debug overhead.
- [ ] Cross-compile for target platforms (`linux`/`darwin`/`windows`, `amd64`/`arm64`) and publish SHA-256 checksums.
- [ ] Provide a dedicated **update command** (e.g., `<app> update` / `--check-update`) and a subtle, asynchronous **outdated-version indicator** in the status bar or About overlay when a newer version is available (cached and opt-outable via config/env var).

### Visible Version, Commit & UTC Timestamp Label
- [ ] Inject build metadata at build time: **semantic version** (`v1.2.3`), **short Git commit SHA** (`a1b2c3d`), and **UTC build timestamp** (ISO-8601).
- [ ] Display this metadata visibly in `--version` and in the TUI's **About/Help overlay or status bar**, including (or linking via OSC 8 terminal hyperlink to) the corresponding **GitHub release/tag or commit URL** (`https://github.com/<owner>/<repo>/releases/tag/v1.2.3`).

### Repository Documentation (`README.md`, `AGENTS.md`, `RELEASE.md`)
- [ ] **`README.md`:** Provide a clear overview, installation instructions, keybinding summary, terminal screenshots/demo GIFs, and `mise` development commands.
- [ ] **`AGENTS.md`:** Document stack conventions, repository layout, essential commands, PTY/snapshot testing rules, and security guardrails for AI coding agents.
- [ ] **`RELEASE.md`:** Document the exact release process:
  - Versioning strategy (SemVer) and changelog updates
  - Pre-release checks (tests, coverage ≥ 80%, PTY/snapshot checks, cross-platform builds, secret scan)
  - Tagging, GitHub Releases / package manager publishing, checksums
  - Rollback/yank procedure

---

## 7. Tooling, Automation, Security & Privacy

### Security Hygiene
- [ ] Never store credentials in plaintext config files; use OS keychains, env vars, or external credential helpers.
- [ ] Commit lockfiles and run automated dependency vulnerability audits in CI.

### Linter, Formatter & Code Duplication Check
- [ ] **Linter:** Configure strict linting rules and fail CI on errors.
- [ ] **Formatter:** Enforce an opinionated auto-formatter verified in check-only mode in CI.
- [ ] **Code duplication check:** Run automated copy-paste / clone detection (e.g., `jscpd` or equivalent).

### `mise` with Useful Commands
- [ ] Pin runtime and CLI tool versions in `mise.toml` (language toolchain, `gitleaks`, `vhs`, etc.).
- [ ] Expose consistent tasks in `mise.toml`:
  - `mise run dev` — run TUI locally with debug logging to a file
  - `mise run build` — build optimized release binary
  - `mise run lint` — run linter and type checks
  - `mise run format` — auto-format code (and `format:check` for CI)
  - `mise run dupes` — run code duplication check
  - `mise run test` — run unit + widget + integration tests with ≥ 80% coverage enforcement
  - `mise run test:e2e` — run PTY / headless terminal E2E tests
  - `mise run secrets` — run `gitleaks` across git history and workspace
  - `mise run media` — record updated screenshots and demo GIFs
  - `mise run check` — run all pre-commit/CI checks in one command

### CI with Gitleaks
- [ ] Configure CI (e.g., GitHub Actions) on every push and pull request:
  - Linter, formatter check, type-check, and code duplication check
  - Unit, widget, integration, and PTY E2E tests enforcing the **≥ 80% coverage** threshold
  - Release build verification across target platforms
  - Dependency vulnerability audit and **Gitleaks** secret scanning (`gitleaks git --no-banner --redact`)
