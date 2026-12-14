# CLI Engineering Guide & Checklist

Technology-agnostic standards and reminders for **creating new Command-Line Interface (CLI) tools** and **auditing or modernizing existing ones**.

> **How to use this guide**
> - **New project:** Walk through each section during initial setup so ergonomics, scriptability, testing, CI, and release automation are baked in from day one.
> - **Existing project:** Use the checkboxes to audit gaps, modernize ergonomics, and verify production readiness.

---

## 1. Architecture & Code Organization

### Split Service / Business Rules from CLI Shell
- [ ] Keep core domain logic, file/network operations, and data processing in plain, reusable library modules separate from argument parsing, prompts, and terminal output formatting.
- [ ] CLI command handlers should be thin adapters: parse flags/config → call service/domain functions → format output & exit code.
- [ ] Ensure core logic can be unit-tested directly in-process without spawning subprocesses.

### Avoid Large Files
- [ ] Keep files small, cohesive, and single-purpose; split files proactively when they grow hard to scan (as a rule of thumb, review anything over ~200–300 lines).
- [ ] Give each subcommand, service, formatter, and config parser its own focused module.

### Avoid Long Inline Strings
- [ ] Never embed large help docs, templates, config scaffolds, SQL/queries, or fixtures as long inline strings in source code.
- [ ] Store long content in external files (`.md`, `.txt`, `.tmpl`, `.json`, etc.) and embed or load them as-is.

### Parameterize Configurable Constants
- [ ] For any constant that can reasonably act as an optional parameter (timeouts, concurrency, retries, API endpoints, output format, paths, log level), expose it via **CLI flags, environment variables, and config files** with a clear precedence order (`flags > env vars > config file > defaults`).
- [ ] Follow platform config/cache/data conventions (XDG Base Directory on Linux/macOS, standard AppData on Windows) and document all supported env vars.

---

## 2. CLI UX, Ergonomics & Scriptability

### POSIX & Modern CLI Conventions
- [ ] Support standard flags consistently: `-h`/`--help` (with concise examples), `-V`/`--version`, `-o`/`--output` or `--format` (`text|table|json|yaml`, plus `--json` shorthand), `-q`/`--quiet`, `-v`/`--verbose`, `--debug`, `--no-color`, and `-y`/`--yes` (non-interactive confirmation).
- [ ] Respect `stdout` vs `stderr` strictly: machine-readable/primary command output goes to `stdout`; logs, progress spinners, warnings, and errors go to `stderr`.
- [ ] Return meaningful, documented exit codes (`0` success, `1` general error, `2` invalid usage/arguments, plus domain-specific codes where helpful).
- [ ] Detect TTYs automatically: disable spinners, interactive prompts, and ANSI colors when piped, redirected, or when `NO_COLOR` / `CI` is set.
- [ ] Provide clear, actionable error messages that explain *what* failed and *how* to fix it.
- [ ] Support shell completions (`bash`, `zsh`, `fish`) and optionally man pages.

### Localization (i18n) & Encoding
- [ ] Keep user-facing messages externalized if multi-language support is needed, and handle UTF-8 / non-ASCII paths and input cleanly across platforms.

### AI & Automation Readiness (MCP Server & Skill Setup)
- [ ] Provide a consistent **output format flag** (`-o`/`--output json` or `--format json`, plus `--json` shorthand) across all data-returning commands—including `--version` and structured error output—with deterministic, documented JSON schemas so AI agents and scripts can parse results reliably without scraping human-formatted text.
- [ ] Ensure every interactive workflow has a non-interactive flag/env equivalent so it works seamlessly in CI and agent pipelines.
- [ ] **Built-in MCP server mode:** Where useful, expose an MCP server subcommand (e.g., `<cli> mcp` over `stdio`) backed by the same core service layer—reserving `stdout` strictly for JSON-RPC frames (all logs to `stderr`/log file) with strict tool schemas, tool annotations (`readOnlyHint`, `destructiveHint`, `dry_run`), and compact paginated outputs—so MCP-capable agents can use it directly without needing a skill.
- [ ] **Agent skill setup (`SKILL.md`):** Ship a portable `SKILL.md` documenting how agents should invoke the CLI (core subcommands, `--output json` schemas, `--dry-run`, exit codes, required env vars) so agents using skills instead of MCP can drive it reliably.

---

## 3. Safety, Resilience & Logging

### Safe Execution
- [ ] Provide `--dry-run` for destructive or state-mutating commands.
- [ ] Perform atomic file writes (write to temp file + atomic rename) so interrupted runs never leave corrupted files.
- [ ] If the CLI uses a database (e.g., local SQLite or remote DB), manage all schema changes via versioned, repeatable, and reversible **migrations** tested on both fresh and existing databases.
- [ ] Handle `SIGINT` / `SIGTERM` gracefully: cancel in-flight work, clean up temp files, and restore terminal state.
- [ ] Design commands to be idempotent whenever possible.

### Structured Logging & Log Levels
- [ ] Route diagnostic output through a centralized logger writing to `stderr` (or an optional `--log-file`) instead of ad-hoc `print`/`console.log`.
- [ ] Support configurable **log levels** (`silent`, `error`, `warn`, `info`, `debug`) via `--log-level` / `LOG_LEVEL` (defaulting to quiet/minimal in normal use). When `--debug` / `debug` level is enabled, emit actionable diagnostics where applicable (e.g., HTTP/RPC timings, SQL queries & query plans/`EXPLAIN`, config resolution).
- [ ] Scrub secrets, tokens, and credentials from logs and error traces automatically.
- [ ] Keep `stderr` clean during normal execution—no unexpected warnings, deprecations, or stack traces.

### MDC & Correlation Context
- [ ] Put ambient run context in one place (MDC-style) and prefix every log line with it: script/subcommand name, generated `run_id`, host, user, cwd, config file, and `--dry-run` flag.
- [ ] In `--json` log mode, emit each field as a JSON key (one object per line) instead of baking it into a string prefix, so logs are machine-joinable.
- [ ] Propagate the context to child processes (env vars) and outbound HTTP calls (`X-Request-Id` header) so server logs can be joined with the CLI run.
- [ ] Keep context values internal (IDs, paths) and redact secrets before adding them.
- [ ] Optional metrics: a `--stats` summary (durations, counts, retries) or OTLP export for long-running commands - off by default, never on `stdout`.

---

## 4. Assets, Media & Documentation

### Project Icon & Visual Demos
- [ ] Include a standard project icon PNG (e.g., `assets/icon.png`) so developer tools and IDEs can auto-detect the repository icon.
- [ ] Include an automated script or `mise` task to record clean **terminal demo GIFs & screenshots** (e.g., via `vhs` or `asciinema` + `agg`) for `README.md` and release notes.

---

## 5. Testing Strategy & Complete Test Catalog

### Core Test Pyramid & Coverage (≥ 80% Minimum)
- [ ] **Unit tests:** Fast, isolated tests for domain/service rules, parsers, config resolution, and formatters.
- [ ] **Integration tests:** Verify command logic against isolated temp directories, mock servers, and fixtures.
- [ ] **End-to-End (E2E) CLI tests:** Spawn the compiled CLI binary as a subprocess, asserting exact exit codes, `stdout` (including `--json` schemas), and clean `stderr` (failing on unexpected warnings/errors).
- [ ] **Coverage threshold (≥ 80%):** Enforce a minimum **80% code coverage** threshold (lines, statements, branches, and functions) in the test runner and CI.

### Enumeration of All Achievable CLI Test Types

| Test Type | What It Verifies | Typical Scope / Trigger |
| :--- | :--- | :--- |
| **Static Analysis, Formatting & Duplication** | Syntax, lint rules, formatting, strict types, dead code, code duplication | Every save & CI |
| **Unit Tests** | Core domain rules, flag/config precedence, formatters, validators | Every commit & CI |
| **Integration Tests** | Filesystem ops, temp dirs, mocked HTTP/APIs, atomic writes | Every PR & CI |
| **Black-Box / Subprocess E2E Tests** | Compiled binary exit codes, `stdout`, `stderr`, pipes, stdin/TTY behavior | Every PR & CI |
| **Snapshot / Golden Output Tests** | Help text, table formatting, JSON schemas, error messages | Every PR & CI |
| **Cross-Platform & Shell Tests** | Linux, macOS, Windows path/line-ending/shell completion behavior | PR / pre-release |
| **Fuzz / Property-Based Tests** | Malformed flags, edge-case inputs, huge stdin streams, special characters | Pre-release / nightly |
| **Performance / Startup Latency Tests** | Cold-start speed, memory footprint, large-input throughput | Pre-release |
| **Security & Secret Scanning** | Command injection hygiene, safe temp files, dependency audit, Gitleaks | Every commit & CI |
| **Smoke / Install Tests** | Clean install via package manager/archive + `--version` & basic command | Post-release |
| **Mutation Tests** | Test suite quality against injected code mutations | Periodic / critical logic |

---

## 6. Build, Packaging, Release & Traceability

### Optimized Release Build & Self-Update
- [ ] Produce optimized, stripped release binaries/bundles without test-only code or debug bloat.
- [ ] Cross-compile for target OS/architectures (e.g., Linux/macOS/Windows, `amd64`/`arm64`) and publish SHA-256 checksums.
- [ ] Provide a dedicated **update command** (e.g., `<cli> update` / `--check-update`) and a cached, non-blocking **outdated-version warning** on startup (printed to `stderr` so it never breaks `stdout`/`--json`, disabled in CI or via `--no-update-check` / env var).

### Visible Version, Commit & UTC Timestamp Label
- [ ] Inject build metadata at build time: **semantic version** (`v1.2.3`), **short Git commit SHA** (`a1b2c3d`), and **UTC build timestamp** (ISO-8601).
- [ ] Display version, commit, UTC timestamp, and the corresponding **GitHub release/tag or commit URL** in `--version` output (and include structured fields in `--version --json`).

### Repository Documentation (`README.md`, `AGENTS.md`, `RELEASE.md`)
- [ ] **`README.md`:** Provide a clear overview, installation instructions, usage examples (including `--output json`), demo GIFs, and `mise` development commands.
- [ ] **`AGENTS.md`:** Document stack conventions, repository layout, essential commands, CLI output/exit-code contracts, and security guardrails for AI coding agents.
- [ ] **`RELEASE.md`:** Document the exact release process:
  - Versioning strategy (SemVer) and changelog updates
  - Pre-release checks (tests, coverage ≥ 80%, cross-platform build, secret scan)
  - Tagging, binary/package publishing (GitHub Releases, Homebrew, mise, npm/PyPI/crates.io/AUR), and checksums
  - Post-release install verification and rollback/yank steps

---

## 7. Tooling, Automation, Security & Privacy

### Security Hygiene
- [ ] Never pass secrets via CLI flags where they leak into process lists (`ps`); prefer env vars, stdin, or OS keychain/credential helpers.
- [ ] Avoid shell-interpolation when invoking subprocesses (pass argument arrays directly to prevent command injection).
- [ ] Commit lockfiles and run automated dependency vulnerability audits in CI.

### Linter, Formatter & Code Duplication Check
- [ ] **Linter:** Configure strict linting rules and fail CI on errors.
- [ ] **Formatter:** Enforce an opinionated auto-formatter verified in check-only mode in CI.
- [ ] **Code duplication check:** Run automated copy-paste / clone detection (e.g., `jscpd` or equivalent).

### `mise` with Useful Commands
- [ ] Pin runtime and CLI tool versions in `mise.toml` (language toolchain, `gitleaks`, `vhs`, etc.).
- [ ] Expose consistent tasks in `mise.toml`:
  - `mise run build` — build optimized release binary
  - `mise run lint` — run linter and type checks
  - `mise run format` — auto-format code (and `format:check` for CI)
  - `mise run dupes` — run code duplication check
  - `mise run test` — run unit + integration tests with ≥ 80% coverage enforcement
  - `mise run test:e2e` — run compiled CLI black-box E2E tests
  - `mise run secrets` — run `gitleaks` across git history and workspace
  - `mise run media` — record updated demo GIFs and screenshots
  - `mise run check` — run all pre-commit/CI checks in one command

### CI with Gitleaks
- [ ] Configure CI (e.g., GitHub Actions) on every push and pull request:
  - Linter, formatter check, type-check, and code duplication check
  - Unit, integration, and CLI E2E tests enforcing the **≥ 80% coverage** threshold
  - Release build verification across target platforms
  - Dependency vulnerability audit and **Gitleaks** secret scanning (`gitleaks git --no-banner --redact`)
