# Desktop App Engineering Guide & Checklist

Technology-agnostic standards and reminders for **creating new desktop applications** (native, Qt/QML, Electron, Tauri, Flutter, etc.) and **auditing or modernizing existing ones**.

> **How to use this guide**
> - **New project:** Walk through each section during initial setup so architecture, native OS polish, accessibility, testing, packaging, CI, and release traceability are built in from day one.
> - **Existing project:** Use the checkboxes to audit gaps, modernize UX/packaging, and verify production readiness.

---

## 1. Architecture & Code Organization

### Split Service / Business Rules from UI & OS Adapters
- [ ] Keep domain logic, validation, state management, persistence, and network clients separate from UI views and OS-specific bindings.
- [ ] Wrap OS integrations (filesystem dialogs, keychain, notifications, clipboard, tray, IPC) behind thin adapter interfaces so core logic stays portable and testable.
- [ ] Ensure business/service logic can be unit-tested headlessly without launching a window or GUI runtime.

### Avoid Large Files
- [ ] Keep files small, cohesive, and single-purpose; split files proactively when they grow hard to scan (as a rule of thumb, review anything over ~200–300 lines).
- [ ] Separate screens/windows, reusable UI components, services, IPC handlers, styles/themes, and native bridges into focused modules.

### Avoid Long Inline Strings
- [ ] Never embed large text blocks, SQL schemas, templates, HTML/SVG blobs, legal/license texts, or fixtures as long inline strings in source code.
- [ ] Store long content in external files (`.md`, `.txt`, `.sql`, `.json`, `.svg`, etc.) and bundle or load them as-is.

### Parameterize Configurable Constants
- [ ] For any constant that can reasonably act as an optional parameter (API endpoints, timeouts, sync intervals, cache limits, feature flags, log level, update channel), expose it via **config/settings, CLI flags, or environment variables** with sensible defaults.
- [ ] Centralize configuration parsing and validation in a single module and document all supported env vars / CLI flags.

### Design System & Reusable Components
- [ ] Define a foundational **design system** with semantic tokens for colors, typography, spacing, border radii, elevation, and motion.
- [ ] Build modular, reusable **UI components** covering all states: default, hover, focus-visible, active, disabled, loading, empty, and error.

---

## 2. Desktop UX, Accessibility & Native Integration

### Accessibility (a11y)
- [ ] Support full keyboard navigation and discoverable keyboard shortcuts across all windows, menus, and dialogs (with visible focus rings and focus restoration).
- [ ] Expose proper accessibility roles, labels, and descriptions to native screen readers (AT-SPI / VoiceOver / Narrator).
- [ ] Respect OS accessibility preferences: high contrast, reduced motion, and system font/DPI scaling.

### Windowing, Multi-Monitor & HiDPI Compatibility
- [ ] Enforce sensible minimum window dimensions and responsive layouts so the UI works cleanly in compact split-screen windows as well as ultrawide displays.
- [ ] Support HiDPI / Retina and fractional display scaling cleanly without blurry icons or clipped controls.
- [ ] Persist and restore window geometry (size, position, maximized state) safely—validating bounds if a monitor was disconnected.
- [ ] Handle single-instance locking or clean multi-window lifecycle as appropriate.

### Dark & Light Mode
- [ ] Follow the OS light/dark theme live by default while allowing a persisted manual override (Light / Dark / System) using semantic color tokens.
- [ ] Ensure native chrome (window titlebar/decorations, menus, dialogs) matches the active theme.

### Localization (i18n / l10n)
- [ ] Externalize all user-facing strings into locale catalogs—avoid hardcoded UI copy.
- [ ] Format dates, times, numbers, and currencies using locale-aware APIs and support pluralization and RTL layouts where needed.

### Native OS Integration & File Hygiene
- [ ] Store user config, app data, cache, and logs in standard OS directories (XDG Base Directory on Linux, `~/Library/...` on macOS, `%APPDATA%`/`%LOCALAPPDATA%` on Windows).
- [ ] Integrate cleanly with native conventions: application menu/shortcuts, file open/save dialogs, clipboard, drag-and-drop, system notifications, and deep links/file associations if relevant.

---

## 3. Assets, Branding & Media

### App Icons & Desktop Integration
- [ ] Provide complete platform icon assets: `.png` (multi-size including `512×512` and `assets/icon.png` for repo icon auto-detection), `.icns` (macOS), `.ico` (Windows), and SVG/hicolor icons + `.desktop` entry (Linux).

### Automated Screenshots & GIF Generator
- [ ] Include a script or `mise` task to capture reproducible **screenshots** (light & dark themes, key window sizes) and **demo GIFs** (via offscreen/headless rendering or UI automation) for `README.md`, app store listings, and release notes.

---

## 4. Resilience, Offline Support & Logging

### Offline-First, Persistence & Crash Recovery
- [ ] Handle offline/flaky networks gracefully with clear status indicators, timeouts, retries/backoff, and local caching where appropriate.
- [ ] Use atomic file writes (temp file + rename) and, if the app uses a local or remote database (e.g., SQLite), manage all schema changes via versioned, repeatable, and reversible **migrations** tested on both fresh and upgraded databases so crashes or updates never corrupt user data.
- [ ] Wrap UI views in error boundaries / crash handlers and guard against losing unsaved user work on window close.

### Structured Logging & Log Levels
- [ ] Route all logs (both UI/renderer and native/main processes) through a centralized logger writing to rotating log files.
- [ ] Support configurable **log levels** (`silent`, `error`, `warn`, `info`, `debug`) via settings toggle, CLI flag (`--log-level debug`), or env var (`LOG_LEVEL`) so users and developers can diagnose issues easily (e.g., IPC traces, slow-operation timings, or local DB query plans/`EXPLAIN` in `debug` mode).
- [ ] Provide an easy way to open or export redacted diagnostic logs (with secrets, tokens, and PII scrubbed automatically).
- [ ] Keep console/stderr logs clean during normal operation—investigate and resolve all unexpected warnings, errors, and uncaught exceptions.

### MDC & Correlation Context
- [ ] Attach ambient context to every log line in both processes via an MDC-style context: `window_id`, `view`, `ipc_request_id`, `request_id`, `trace_id`, `account_id`/`user_id` when signed in.
- [ ] Correlate renderer and main: the renderer sends an `ipc_request_id` (and trace id) with each call, the main process echoes it in its logs and downstream requests.
- [ ] Clear/restore the context around each IPC handler and async task; never leak one window's context into another.
- [ ] Include the context in crash reports and the exported diagnostics bundle.
- [ ] Optional metrics (opt-in): startup time, IPC latency, memory, crash-free sessions - bounded labels (`view`, `operation`), never paths or content.

---

## 5. Testing Strategy & Complete Test Catalog

### Test IDs (Stripped / Disabled in Release Builds)
- [ ] Prefer accessible roles/labels first; use stable test IDs (`data-testid`, `objectName`, accessibility IDs) where needed for automated UI tests.
- [ ] Strip test-only IDs, debug hooks, and dev tools from final production/release builds whenever the stack supports it.

### Core Test Pyramid & Coverage (≥ 80% Minimum)
- [ ] **Unit tests:** Fast, isolated headless tests for domain/service logic, state stores, migrations, and utilities.
- [ ] **Component & Integration tests:** Verify UI components, IPC/bridge contracts, and local storage/service wiring.
- [ ] **Offscreen / Headless UI & E2E tests:** Launch the app offscreen in CI to verify critical user flows, window rendering, and **fail automatically on unexpected console/stderr warnings, errors, or crashes**.
- [ ] **Coverage threshold (≥ 80%):** Enforce a minimum **80% code coverage** threshold (lines, statements, branches, and functions) in the test runner and CI.

### Enumeration of All Achievable Desktop App Test Types

| Test Type | What It Verifies | Typical Scope / Trigger |
| :--- | :--- | :--- |
| **Static Analysis, Formatting & Duplication** | Syntax, lint rules, formatting, strict types, dead code, code duplication | Every save & CI |
| **Unit Tests** | Domain logic, service rules, state management, parsers, migrations | Every commit & CI |
| **Component / Widget Tests** | Isolated UI components: states, keyboard focus, bindings | Every commit & CI |
| **Integration & IPC Tests** | UI ↔ native/backend bridge, filesystem adapters, local DB | Every PR & CI |
| **Headless / Offscreen E2E UI Tests** | Full user journeys, zero unexpected console/stderr warnings or crashes | Every PR & CI |
| **Visual Regression Tests** | Pixel/layout stability across light/dark themes, window sizes, HiDPI | PR / nightly |
| **Accessibility (a11y) Tests** | Keyboard-only flows, screen-reader labels/roles, contrast, font scaling | PR / pre-release |
| **Cross-OS & Packaging Tests** | Clean install, launch, and uninstall on Linux, macOS, and Windows | Pre-release |
| **Performance, Startup & Memory Tests** | Cold-start time, idle CPU/RAM, memory leak checks over long sessions | Pre-release |
| **Offline & Crash Recovery Tests** | Network loss, atomic saves, migration rollback, graceful restart | Pre-release |
| **Security & Sandbox Tests** | IPC validation, least-privilege sandbox, keychain storage, dependency audit, Gitleaks | Every commit & CI |
| **Smoke / Update Tests** | Upgrade from previous release version without data loss | Post-build / pre-release |
| **Mutation Tests** | Test suite strength against injected code mutations | Periodic / critical logic |

---

## 6. Build, Packaging, Release & Traceability

### Optimized & Minified Release Build
- [ ] Produce optimized, minified/stripped release builds without test-only IDs, dev menus, or debug symbols bundled into user artifacts (keep symbols separately for crash symbolication).
- [ ] Package cleanly for target platforms (e.g., AppImage / Flatpak / PKGBUILD / `.deb`, signed/notarized `.dmg`, signed `.msi`/`.msix`) with SHA-256 checksums.
- [ ] Provide a dedicated **update command** (e.g., `<app> update` / `--update` / `--check-update`) and a clear, non-intrusive **outdated-version indicator** (badge/banner in the UI or About dialog, checked asynchronously and opt-outable) whenever the app is not on the latest release.

### Visible Version, Commit & UTC Timestamp Label
- [ ] Inject build metadata at build time: **semantic version** (`v1.2.3`), **short Git commit SHA** (`a1b2c3d`), and **UTC build timestamp** (ISO-8601).
- [ ] Expose a dedicated **version command/flag** (e.g., `<app> version` / `--version`, plus `--json` if scriptable) and display a visible label in the **About dialog** / settings footer showing version, commit, and UTC timestamp, linked directly to the corresponding **GitHub release/tag or commit URL** (`https://github.com/<owner>/<repo>/releases/tag/v1.2.3`).

### Repository Documentation (`README.md`, `AGENTS.md`, `RELEASE.md`)
- [ ] **`README.md`:** Provide a clear app overview, install/download instructions, light/dark screenshots & demo GIFs, and `mise` build/dev commands.
- [ ] **`AGENTS.md`:** Document stack conventions, repository layout, essential commands, offscreen UI test rules, and security/packaging guardrails for AI coding agents.
- [ ] **`RELEASE.md`:** Document the exact release process:
  - Versioning strategy (SemVer) and changelog updates
  - Pre-release checks (tests, coverage ≥ 80%, offscreen UI checks, test-ID strip check, secret scan)
  - Code signing, notarization, packaging, checksums, and distribution channels
  - Post-release clean-install verification and rollback steps

---

## 7. Tooling, Automation, Security & Privacy

### Desktop Security & Privacy Hygiene
- [ ] Enable renderer/process sandboxing and strict IPC input validation; never expose raw shell/filesystem privileges to untrusted web/UI content.
- [ ] Store secrets, API keys, and tokens in the **OS keychain/secret service**—never plaintext config files or `localStorage`.
- [ ] Commit lockfiles and run automated dependency vulnerability audits in CI.
- [ ] Respect user privacy: opt-in telemetry only, minimal network calls, transparent data handling.

### Linter, Formatter & Code Duplication Check
- [ ] **Linter:** Configure strict linting rules for both UI and native/backend code and fail CI on errors.
- [ ] **Formatter:** Enforce an opinionated auto-formatter verified in check-only mode in CI.
- [ ] **Code duplication check:** Run automated copy-paste / clone detection (e.g., `jscpd` or equivalent).

### `mise` with Useful Commands
- [ ] Pin runtime and build tool versions in `mise.toml` (language/SDK tools, `gitleaks`, etc.).
- [ ] Expose consistent tasks in `mise.toml`:
  - `mise run dev` — launch app locally in dev/debug mode
  - `mise run build` — produce optimized, minified release build (without test IDs)
  - `mise run package` — build platform installers/packages + checksums
  - `mise run lint` — run linter and type checks
  - `mise run format` — auto-format code (and `format:check` for CI)
  - `mise run dupes` — run code duplication check
  - `mise run test` — run unit + integration tests with ≥ 80% coverage enforcement
  - `mise run test:e2e` — run offscreen/headless UI E2E tests
  - `mise run secrets` — run `gitleaks` across git history and workspace
  - `mise run media` — capture updated screenshots and demo GIFs
  - `mise run check` — run all pre-commit/CI checks in one command

### CI with Gitleaks
- [ ] Configure CI (e.g., GitHub Actions) on every push and pull request:
  - Linter, formatter check, type-check, and code duplication check
  - Unit, integration, and offscreen UI tests enforcing the **≥ 80% coverage** threshold
  - Release build & packaging verification across target OSes
  - Dependency vulnerability audit and **Gitleaks** secret scanning (`gitleaks git --no-banner --redact`)
