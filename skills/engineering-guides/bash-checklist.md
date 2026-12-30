# Bash Scripting Engineering Guide & Checklist

Standards and reminders for **writing, reviewing and modernizing Bash scripts** - installers, automation, CI helpers, dotfile glue, cron jobs, and small CLI tools. Most items apply equally to POSIX `sh` and other shells; where they differ, the guide says so.

> **How to use this guide**
> - **New script:** Walk through each section while writing it so strict mode, quoting, logging, cleanup, tests and CI are right from the first line.
> - **Existing script:** Use the checkboxes to audit it - the usual suspects are unquoted variables, missing `set -euo pipefail`, silent `cd`, ignored exit codes, and noisy stderr.
> - Related guides: [CLI Checklist](cli-checklist.md) for anything with a real command-line interface, [Build & Disk Hygiene Guide](build-hygiene.md) for what the script leaves on disk.

---

## 1. Structure & Organization

### Start With the Right Skeleton
- [ ] Use an explicit shebang: `#!/usr/bin/env bash` for Bash, `#!/bin/sh` only if the script is truly POSIX.
- [ ] Enable strict mode at the top of every Bash script: `set -euo pipefail` (plus `shopt -s nullglob globstar` when useful). For `sh`, emulate with `set -eu` and handle pipelines explicitly.
- [ ] Set `IFS=$'\n\t'` if the script relies on default word splitting.
- [ ] Make the script executable (`chmod +x`) and keep the header comment: purpose, usage, dependencies, and a one-line example.

### Split Before It Grows
- [ ] Keep scripts small and single-purpose; anything over ~200-300 lines should become a `lib/` of sourced files plus a thin entry point.
- [ ] Put reusable functions in `lib/<topic>.sh`, source them with `# shellcheck source=...` annotations, and keep the entry script as wiring only.
- [ ] One concern per function; name functions `verb_noun` (`install_skill`, `parse_args`) and use `local` for every variable inside them.

### No Long Inline Strings
- [ ] Never embed large templates, SQL, HTML, JSON fixtures or long messages in the script; keep them in files and read them (`cat file`, heredocs for small blocks only).
- [ ] Use a heredoc (`<<'EOF'`, quoted delimiter so nothing expands) for multi-line text, and `printf` over `echo` for anything with escapes or leading dashes.

### Parameterize Configurable Values
- [ ] Expose paths, URLs, timeouts, retries and ports as environment variables or flags with defaults: `URL="${1:-${MYAPP_URL:-http://localhost:8080}}"`.
- [ ] Never hardcode personal paths (`/home/<user>`), hostnames or credentials; use `$HOME`, `${XDG_CONFIG_HOME:-$HOME/.config}` and env vars.
- [ ] Resolve the script's own directory with `SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"` - not `$0`, which breaks when sourced.

---

## 2. Safety & Correctness

### Quoting & Expansion
- [ ] Quote every expansion: `"$var"`, `"${arr[@]}"`, `"$(command)"`. Only leave it unquoted when splitting is exactly what you want.
- [ ] Use `${var:-default}`, `${var:?message}`, `${var#prefix}` instead of fragile string manipulation.
- [ ] Prefer `[[ ... ]]` (Bash) over `[ ... ]`, `(( ... ))` for arithmetic, and `$(( ))` with quotes not required only inside arithmetic.
- [ ] Use arrays for lists of arguments and paths; never build command strings and `eval` them.
- [ ] Prefer `printf '%s\n' "$x"` over `echo "$x"` (`echo -e`, leading `-n`, and backslashes are portability traps).

### Files, Loops & User Input
- [ ] Read input with `while IFS= read -r line; do ... done < file` (never `for line in $(cat file)`).
- [ ] Never parse `ls` output; use globs or `find ... -print0` with `while IFS= read -r -d '' file`.
- [ ] Handle filenames with spaces, newlines and leading dashes: quote, use `--` before paths in commands, and `./*` not `*` where relevant.
- [ ] Use `mktemp` (or `mktemp -d`) for temp files, never predictable `/tmp/name` paths.
- [ ] Write output atomically when it matters: write to a temp file in the same directory and `mv` it into place.

### Errors, Exit Codes & Cleanup
- [ ] Check every command whose failure matters; never ignore an exit code silently (`|| true` only with a comment explaining why).
- [ ] Set a `trap` for cleanup on `EXIT` (and `INT`/`TERM` for long-running work): remove temp dirs, restore terminal state, stop children.
- [ ] Add an `ERR` trap that reports the failing line: `trap 'echo "ERROR: ${BASH_SOURCE[0]}:${LINENO}: $BASH_COMMAND failed" >&2' ERR`.
- [ ] Return meaningful exit codes (`0` ok, `1` general error, `2` usage, domain codes documented) and `exit` with them explicitly.
- [ ] Be aware of `set -e` gotchas: it does not fire inside `if cmd; then`, `cmd || ...`, subshells of some constructs, or command substitutions in assignments. Check those explicitly.
- [ ] Avoid `cd` without checking (`cd "$dir" || exit 1`) and restore the previous directory when you must move.

### Security
- [ ] Never pass secrets as command-line arguments (they leak to `ps`); use env vars, stdin, or a credentials file with tight permissions.
- [ ] Validate and quote all external input; treat `eval`, `source` of downloaded files, and unquoted `$@` as dangerous by default.
- [ ] Do not `curl | bash` in your own scripts; download, verify (checksum/signature), then run.
- [ ] Run with the least privilege: no `sudo` inside the script unless it is the point, and never `chmod 777`.
- [ ] Check required dependencies early: `command -v jq >/dev/null || { echo "missing: jq" >&2; exit 1; }`.

### Idempotency & Dry Runs
- [ ] Make installers and mutating scripts idempotent - re-running them must not duplicate entries, links or config blocks (guard with existence checks, `ln -sfn`, marker blocks).
- [ ] Offer `--dry-run` for anything destructive, and print exactly what would change.
- [ ] Never delete or overwrite user files silently; back up or ask.

---

## 3. Logging, Warnings & Output

### Logs to `stderr`, Data to `stdout`
- [ ] Keep `stdout` for the script's actual output (data, JSON, a generated file path); send every log, warning and error to `stderr`.
- [ ] Use one small logging function set with levels and a consistent prefix:
  ```bash
  log()  { printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*" >&2; }
  warn() { printf 'WARN: %s\n' "$*" >&2; }
  die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
  ```
- [ ] Support a verbosity switch: `--quiet`, `--verbose`, `--debug` / `LOG_LEVEL`, with `debug` enabling `set -x` (`PS4='+${BASH_SOURCE[0]}:${LINENO}: '`).
- [ ] For long-running scripts, log to a file (`--log-file`, `${XDG_STATE_HOME:-$HOME/.local/state}/<app>/<app>.log`) and rotate/trim it; keep the human-readable summary on stderr.
- [ ] Never log secrets, tokens, passwords, full headers or personal data. Redact before logging: `token=${TOKEN:0:4}...`.
- [ ] Keep stderr clean on success: no stray warnings, deprecations, or `set -x` noise unless requested.

### MDC & Correlation Context
- [ ] Keep run context in variables and prefix every line through the log functions: `SCRIPT`, generated `RUN_ID` (`"$(date +%s)-$$"`), host, user, cwd, and the active subcommand/phase.
  ```bash
  CTX="[${SCRIPT} run=${RUN_ID} host=$(hostname -s) user=${USER}]"
  log() { printf '%s %s\n' "$CTX" "$*" >&2; }
  ```
- [ ] For JSON logs (`--log-format json`), emit one object per line with `jq -cn --arg ...` so fields stay parseable instead of a string prefix.
- [ ] Export the context to child processes (`RUN_ID=... mycommand`) and pass `X-Request-Id` on HTTP calls so server logs can be joined with the script run.
- [ ] Include the context in error traps (`ERR`) and in the final summary.
- [ ] Optional metrics: time the main phases and print a `--stats`/debug summary (durations, counts, retries) to stderr - never to stdout. For scheduled cron/Dagu jobs, optionally emit an atomic `statlite-metrics/v1` JSON snapshot (cumulative run count, failures in `responses_5xx_total`, cumulative duration, `status: UP|DOWN`) on success/failure hooks so pull-based monitors like StatLite can track job health.

### Messages People Can Act On
- [ ] Error messages say *what* failed, *where* (line/function), and *how to fix it* - not just "failed".
- [ ] Show progress for long operations (`[2/5] installing ...`), skip spinners when not attached to a TTY.
- [ ] Use ANSI colors only on a TTY and respect `NO_COLOR` / `--no-color`.
- [ ] Collect failures instead of dying on the first one when it is safe, then summarize and exit non-zero.

---

## 4. CLI UX for Scripts

- [ ] Provide `-h`/`--help` with usage, examples, options and exit codes; support `-V`/`--version` when the script is distributed.
- [ ] Parse flags explicitly (`getopts` or a `while [[ $# -gt 0 ]]; case $1 in ... esac` loop with `shift`); `--` ends options.
- [ ] Validate arguments and fail fast with usage on `stderr` and exit code `2`.
- [ ] Offer non-interactive equivalents for every prompt (`-y`/`--yes`, `--no-input`) so the script works in CI and agent pipelines, and detect `[ -t 0 ]` before asking anything.
- [ ] Emit machine-readable output (`--json`, `-o json`) when the result is data, not prose.
- [ ] Handle `SIGINT` gracefully: cleanup trap, no half-written files, exit `130`.

---

## 5. Linting, Formatting & Static Analysis

- [ ] **shellcheck** on every script (`shellcheck -S warning scripts/*.sh`), and fix the findings - never ignore them globally.
  - Every `# shellcheck disable=SCxxxx` must be justified on the same line (`# source path is dynamic`), scoped to the next line, and rare.
- [ ] **shfmt** for formatting (`shfmt -w -i 2 -ci scripts/`), enforced in check mode in CI (`shfmt -d -i 2 -ci scripts/`). Choose tabs or spaces once, via `.editorconfig`, and stick to it.
- [ ] `bash -n script.sh` syntax check for every script in CI (and `checkbashisms` / `dash -n` if the script claims POSIX `sh`).
- [ ] **actionlint** for GitHub Actions workflow YAML that embeds shell snippets.
- [ ] `.editorconfig` covering `*.sh` (indent style, final newline, LF endings).
- [ ] Optional: `bashate`, `shellcheck` severity gating, and a duplication check for copy-pasted function blocks.
- [ ] Treat warnings as errors in CI - a clean local run with a pinned shellcheck version, not "it passes on my machine".

---

## 6. Testing Strategy & Complete Test Catalog

### Framework & Coverage
- [ ] Use a real test framework: **bats-core** (most common), **shellspec**, or **shunit2** - never run the script and eyeball it.
- [ ] Test each function in isolation (source the `lib/` files) and each subcommand end-to-end as a subprocess with a controlled environment (`env -i`, temp `HOME`, fixed `PATH`, `LC_ALL=C`).
- [ ] Cover the happy path, every error path (missing arg, bad config, missing dependency, permission denied), and edge cases (spaces/newlines in paths, empty input, huge input).
- [ ] Use `mktemp -d` fixtures and a cleanup trap; never touch the real `$HOME` in tests.
- [ ] Assert exit codes, `stdout` *and* `stderr` (fail on unexpected warnings), and side effects (files created, links, config content).
- [ ] Measure coverage with `kcov` or `bashcov` where practical, and enforce a threshold (≥ 80%) in CI.
- [ ] Keep the shellcheck/shfmt run as a test too: static analysis is part of the suite.

### Enumeration of All Achievable Shell Script Test Types

| Test Type | What It Verifies | Typical Scope / Trigger |
| :--- | :--- | :--- |
| **Syntax Check (`bash -n`)** | Parse errors, unterminated constructs | Every save & CI |
| **Static Analysis (shellcheck)** | Quoting, portability, dangerous patterns, dead code | Every save & CI |
| **Formatter Check (shfmt)** | Consistent style, diffs rejected | Every save & CI |
| **Unit Tests** | Individual functions with sourced libs, mocks on `PATH` | Every commit & CI |
| **Integration Tests** | Real filesystem in temp dirs, real tools (git, curl, jq) | Every PR & CI |
| **End-to-End Tests** | The full script as a subprocess: exit codes, stdout, stderr, generated files | Every PR & CI |
| **Golden / Snapshot Tests** | `--help`, error messages, rendered output | Every PR & CI |
| **Matrix Tests** | bash 3.2 (macOS) / 4.x / 5.x, `dash`, Linux & macOS (Docker or CI runners) | PR / nightly |
| **Idempotency Tests** | Running twice produces the same result, no duplicates | Every PR & CI |
| **Dry-Run Tests** | `--dry-run` changes nothing | Every PR & CI |
| **Log & Context Tests** | Context prefix/JSON fields on every line, redaction, `--quiet` silence | Every PR & CI |
| **Fuzz / Property Tests** | Weird filenames, huge input, hostile env vars, malformed flags | Nightly / pre-release |
| **ShellCheck-In-CI Gate** | Zero warnings with a pinned version | Every commit & CI |
| **Security Tests** | No secrets in process list/logs, safe temp files, no `eval` of input, Gitleaks | Every commit & CI |
| **Performance Tests** | Large directory/file counts, startup time | Pre-release |
| **Smoke / Install Tests** | Installed from a clean machine/container and the documented example works | Post-release |

---

## 7. Documentation & Maintenance

- [ ] Header comment in every script: what it does, usage, options, dependencies, exit codes.
- [ ] `README.md` with copy-pasteable examples for each common task, and a note on supported shells/platforms.
- [ ] `AGENTS.md` (or `CONTRIBUTING.md`) with conventions: strict mode, shellcheck/shfmt versions, test command, and the "no secrets, no personal paths" rule.
- [ ] Keep a changelog and SemVer tags for distributed scripts; stamp version + commit + UTC date when the script reports `--version`.
- [ ] Deprecate flags with a warning before removing them.

---

## 8. Tooling, Automation & CI

### `mise` with Useful Commands
- [ ] Pin `shellcheck`, `shfmt`, `bats`, `actionlint`, `gitleaks` in `mise.toml`.
- [ ] Expose consistent tasks:
  - `mise run lint` - `bash -n` + shellcheck on every script
  - `mise run format` - shfmt write (and `format:check` for CI)
  - `mise run test` - bats/shellspec suite with coverage
  - `mise run secrets` - `gitleaks git --no-banner --redact`
  - `mise run check` - lint + format:check + test + secrets in one command

### Pre-commit & CI
- [ ] Pre-commit hooks (shellcheck, shfmt, gitleaks) so bad scripts never reach CI.
- [ ] CI on every push/PR: syntax, shellcheck (pinned), shfmt diff, tests on a bash/dash/OS matrix, Gitleaks, and actionlint for workflows.
- [ ] Fail the build on any warning; keep the CI shellcheck version identical to the local pinned one.
- [ ] Publish test logs and coverage as artifacts.

### Disk Hygiene
- [ ] Clean temp files with traps; never leave build artifacts or downloaded tarballs behind (see [Build & Disk Hygiene Guide](build-hygiene.md)).
- [ ] Log files are bounded (rotation or truncation), not growing forever.
