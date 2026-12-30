# Mobile App Engineering Guide & Checklist

Technology-agnostic standards and reminders for **creating new mobile applications** (native Android/iOS, Kotlin Multiplatform, Flutter, React Native, .NET MAUI, etc.) and **auditing or modernizing existing ones**. Android is used as the reference platform, but every concept has an equivalent on iOS and cross-platform stacks.

> **How to use this guide**
> - **New project:** Walk through each section during initial setup so architecture, platform polish, accessibility, testing, signing, and release traceability are built in from day one.
> - **Existing project:** Use the checkboxes to audit gaps, modernize UX, shrink the APK, and verify store readiness.
> - Related guides: [Frontend Checklist](frontend-checklist.md), [Backend Checklist](backend-checklist.md), [Build & Disk Hygiene Guide](build-hygiene.md).

---

## 1. Architecture & Code Organization

### Layered, Feature-First Structure
- [ ] Organize by feature (e.g., `feature/auth`, `feature/feed`) with clear `ui/`, `domain/`, and `data/` boundaries instead of one giant `utils/` or a layer-only tree.
- [ ] Keep domain rules and use cases free of Android/framework types so they can be tested on a plain JVM.
- [ ] Repository interfaces in domain, implementations (network, database, preferences) in data; inject dependencies (Hilt/Koin/`@Inject`/providers) instead of global singletons.
- [ ] Use unidirectional data flow: immutable UI state, single source of truth, events from UI to a ViewModel/store, no business logic in composables/widgets/activities.

### Avoid Large Files
- [ ] Keep files small, cohesive, and single-purpose; split files proactively when they grow hard to scan (review anything over ~200–300 lines).
- [ ] Separate screens, reusable components, view models, navigation, theme, and platform bridges into focused modules.

### Avoid Long Inline Strings
- [ ] Never embed large text blocks, JSON fixtures, HTML/SVG, SQL, or legal texts as long inline strings; store them in resources or asset files.
- [ ] Put every user-facing string in resource files (`strings.xml`, `.strings`, ARB), never in code.

### Parameterize Configurable Constants
- [ ] Expose API endpoints, timeouts, retry counts, feature flags, and limits via build config, resources, or remote config with sensible defaults per flavor/environment.
- [ ] Centralize configuration in one module and document every key; never hardcode production URLs or ad/analytics IDs in source.

### Design System & Reusable Components
- [ ] Define semantic design tokens (color, typography, spacing, shape, motion) instead of hardcoded values.
- [ ] Build reusable components with all states: default, pressed, focused, disabled, loading, empty, error, offline.

---

## 2. Mobile UX, Accessibility & Platform Integration

### Platform Conventions
- [ ] Follow the platform design language (Material 3 on Android, HIG on iOS) rather than porting desktop/web UI patterns.
- [ ] Support system back navigation and the predictive-back gesture (Android 13+/14+); never intercept back without handling it correctly.
- [ ] Use edge-to-edge layouts with proper window insets, display cutouts, and navigation/status bar handling.

### Responsive Layouts & Multiple Form Factors
- [ ] Adapt to phones, small phones, tablets, foldables, and landscape using window size classes instead of a single stretched layout.
- [ ] Handle configuration changes (rotation, resize, multi-window) without losing state.
- [ ] Respect system font scaling (up to 200%), display size, and dark mode; support dynamic color where appropriate.

### Accessibility (a11y)
- [ ] Every interactive element has a meaningful label/content description; decorative images are excluded from the accessibility tree.
- [ ] Touch targets are at least 48×48 dp with adequate spacing; maintain WCAG AA contrast.
- [ ] Support screen readers (TalkBack / VoiceOver), keyboard navigation, switch access, and focus order; announce state changes (loading, errors, snackbars).
- [ ] Respect reduced-motion and high-contrast preferences.

### Lifecycle, State Restoration & Process Death
- [ ] Survive process death and recreation: persist screen state in `SavedStateHandle`/`Bundle` or a store, not in singletons.
- [ ] Never hold Activity/Fragment `Context` in long-lived objects; release resources in the correct lifecycle callbacks.

### Permissions
- [ ] Request the minimum permissions, just in time with rationale; handle granted, denied, and permanently denied (route to app settings).
- [ ] Degrade gracefully when permission is missing (e.g., pick a photo via the system picker instead of requesting storage access).
- [ ] Keep the manifest clean of unused permissions and declare special permissions (exact alarms, foreground service types, notification listeners) only when truly needed.

### Storage & Data Safety
- [ ] Use scoped storage / system photo pickers / Storage Access Framework; avoid broad file permissions.
- [ ] Store structured data in a database (Room/SQLite, Core Data) and small settings in DataStore/UserDefaults; never in shared preferences as plaintext blobs.
- [ ] Keep secrets and auth tokens in the platform keystore (Android Keystore, iOS Keychain) with encryption at rest; no secrets in resources, BuildConfig, or source.
- [ ] Define backup rules (Android Auto Backup/data extraction rules, iCloud) that exclude tokens, caches, and sensitive files; provide export/import for user-owned data.

### Background Work & Battery
- [ ] Use the platform scheduler (WorkManager on Android) with constraints, backoff, and unique work names instead of raw services or keep-alive loops.
- [ ] Respect Doze/battery optimization and Android background-execution limits; do not ask users to disable battery optimization unless it is the core function.
- [ ] Use the correct foreground-service type and notification when long-running work is unavoidable; schedule with `AlarmManager` inexact/`setWindow` unless exact timing is essential.

### Notifications, Intents & Integrations
- [ ] Use notification channels with user-meaningful names, ask for the notification permission at the right moment, and deep-link taps into the right screen.
- [ ] Register only needed intent filters; verify App Links (`assetlinks.json`) / Universal Links instead of relying on unverified deep links.
- [ ] Integrate with the share sheet, system pickers, shortcuts, widgets, and quick-settings tiles only where they add real value.
- [ ] Handle IME (keyboard) insets, correct `inputType`/keyboard types, autofill, and password managers.

### App Functions & Agent Integrations
- [ ] Treat app functions as a public API: expose a small, intentional set of actions through the platform mechanism (Android `AppFunctionService`, iOS App Intents, or the cross-platform equivalent) instead of letting an agent drive your UI.
- [ ] Keep function IDs, schemas, and descriptions stable and versioned; document each function's inputs, outputs, side effects, and required permissions in one place.
- [ ] Declare the service with `android:permission="android.permission.BIND_APP_FUNCTION_SERVICE"`, `android:exported="true"`, and the `android.app.appfunctions.AppFunctionService` intent filter, and point it at a minimal metadata XML asset; review every added function like a new external endpoint. Start with a single service - before Android 17 only one enabled `AppFunctionService` per app is supported.
- [ ] Declare it once and ship it in every variant: on older phones the manifest entry and metadata XML are ignored, and the service is never bound or instantiated, so it cannot crash and does not need to be removed by build flavor, manifest overlay, or runtime code. Keep the app fully usable without app functions, and guard only direct references to platform classes with SDK checks.
- [ ] Control exposure at runtime with the platform state (`setAppFunctionEnabled`, and `enabledByDefault` in the metadata where available) instead of deleting code or the component; a disabled function is not discoverable and cannot be executed.
- [ ] Run handlers in the domain layer with the same authentication, permission, and validation checks as the UI; treat arguments as untrusted, confirm destructive actions, respect cancellation, and return structured errors instead of crashing.
- [ ] Test on a supported device/emulator: discovery, execution, disabled state, cancellation, permission denial, malformed arguments, and process death - plus plain-JVM tests for the handler logic.

### Localization (i18n / l10n)
- [ ] Externalize all strings, use plurals and formatted resources, support RTL layouts and per-app language selection (Android 13+).
- [ ] Format dates, times, numbers, and currencies with locale-aware APIs; never concatenate translated sentences.

---

## 3. Assets, Branding & Media

- [ ] Provide a complete adaptive launcher icon (foreground, background, monochrome), themed icon, round icon, and all density buckets; include a 512×512 Play Store icon.
- [ ] Prepare store assets: feature graphic, phone/tablet/foldable screenshots (light and dark), localized listings, and a preview video.
- [ ] Include a script or `mise` task that regenerates screenshots deterministically (device farm, Paparazzi/Roborazzi, or emulator automation).
- [ ] Keep app size lean: use WebP/AVIF, vector drawables, `resConfigs` for shipped locales, and Android App Bundles so only needed resources are delivered.

---

## 4. Resilience, Offline Support & Logging

### Offline-First & Sync
- [ ] Treat local storage as the source of truth for read paths and sync in the background; show clear online/offline/syncing states.
- [ ] Use a durable sync queue with retries/backoff and idempotent requests; define conflict resolution explicitly.
- [ ] Handle slow and flaky networks: timeouts, cancellation, retry policy, and a "last updated" indicator.

### Persistence & Migrations
- [ ] Version every schema change with tested, repeatable migrations on both fresh installs and upgraded databases.
- [ ] Write atomically (temp file + rename) and verify data integrity after crashes; never lose unsaved user input on process death.

### Error Handling & Crash Reporting
- [ ] Provide meaningful empty, error, and loading states with retry actions; never show raw stack traces to users.
- [ ] Install a last-chance crash/ANR handler; report crashes with opt-in or privacy-compliant tooling and map obfuscated stack traces with uploaded mapping files.

### Structured Logging & Log Levels
- [ ] Route logs through one logger with levels (`error`, `warn`, `info`, `debug`) controlled by build type or a developer setting.
- [ ] Strip or no-op verbose logs in release builds; never log tokens, PII, or request bodies.
- [ ] Offer an in-app way to export redacted diagnostics; keep logcat/stderr clean of unexpected warnings in normal operation.
- [ ] Enable StrictMode (disk/network on main thread, leaked closables) in debug builds and fix everything it reports.

### MDC & Correlation Context
- [ ] Attach ambient context to every log line via an MDC-style context: `session_id`, `account` (vault/identity), `screen`/route, `request_id`, `trace_id`, and an internal `user_id` - never an e-mail, phone number or message content.
- [ ] Populate the context at navigation/app-start boundaries and clear it on logout/account switch; process death and recreation must rebuild it from saved state.
- [ ] Include the context in crash/ANR reports and exported diagnostics so a user report can be traced to a session and screen.
- [ ] Track product and performance metrics (cold/warm start, screen render time, ANR/crash-free rate, network error rate) with the same context, opt-in and consent-respecting.
- [ ] Keep metric labels bounded (`screen name`, `error type`) - no raw IDs or free text.

---

## 5. Testing Strategy & Complete Test Catalog

### Test IDs
- [ ] Prefer semantics/accessibility labels; add stable test tags only where needed and disable or strip them in release builds.

### Core Pyramid & Coverage (≥ 80% Minimum)
- [ ] **Unit tests:** pure Kotlin/Swift/Dart business rules, view models, mappers, and migration tests on the JVM.
- [ ] **UI/component tests:** Compose UI tests / Espresso / XCTest for screen states, navigation, and accessibility semantics.
- [ ] **Integration tests:** repository + database + network (fake server) wiring.
- [ ] **Instrumented E2E tests:** critical journeys on emulators/devices, failing on unexpected logs or crashes.
- [ ] **Coverage threshold (≥ 80%):** enforce lines, branches, and functions in the test runner and CI.

### Enumeration of All Achievable Mobile Test Types

| Test Type | What It Verifies | Typical Scope / Trigger |
| :--- | :--- | :--- |
| **Static Analysis, Formatting & Duplication** | Lint rules, formatting, strict types, dead code, copy-paste | Every save & CI |
| **Unit Tests** | Domain logic, view models, mappers, parsers | Every commit & CI |
| **UI Component Tests** | Screen states, navigation, semantics, focus order | Every commit & CI |
| **Screenshot / Golden Tests** | Pixel stability across themes, font scales, locales, sizes | PR / nightly |
| **Integration Tests** | Repository, database migrations, network layer with fakes | Every PR & CI |
| **Instrumented E2E Tests** | Full user journeys on emulator/device with zero unexpected logs | Every PR & CI |
| **Device Matrix Tests** | Min/target/max API levels, small phone, tablet, foldable | Nightly / pre-release |
| **Accessibility Tests** | TalkBack/VoiceOver flows, contrast, touch targets, font scaling | PR / pre-release |
| **Network Condition Tests** | Offline, high latency, packet loss, retry and sync behavior | Pre-release |
| **Migration & Upgrade Tests** | Install previous version, upgrade, verify no data loss | Pre-release |
| **Startup, Memory & Battery Benchmarks** | Cold/warm start, jank, memory leaks, baseline profiles | Pre-release / nightly |
| **Monkey / Fuzz Tests** | Random input robustness and crash-free sessions | Nightly |
| **Security Tests** | Exported components, deeplink validation, dependency audit, Gitleaks | Every commit & CI |
| **Store / Packaging Tests** | Signed bundle installs, in-app updates, backup/restore | Post-build / pre-release |
| **Mutation Tests** | Strength of the test suite against injected mutations | Periodic / critical logic |

---

## 6. Build, Signing, Release & Traceability

### Optimized Release Build
- [ ] Enable R8/ProGuard minification, resource shrinking, and remove debug logging, test tags, and dev menus from release variants.
- [ ] Ship an Android App Bundle (`.aab`) for Play and signed APKs for direct distribution; publish SHA-256 checksums for GitHub/F-Droid releases.
- [ ] Generate and upload ProGuard/R8 mapping files and native symbols for crash deobfuscation; generate baseline profiles for startup performance.

### Signing & Secrets
- [ ] Keep signing keystores, `keystore.properties`, and store credentials outside the repo (env vars or untracked local files); use Play App Signing.
- [ ] Automate version bumping and tagging; never hand-edit version codes inconsistently.

### Update Path & Compatibility
- [ ] Provide an in-app update flow (Play In-App Updates flexible/immediate) and a non-intrusive outdated-version indicator.
- [ ] Version the backend API and keep old clients working; use a force-update gate only for breaking security fixes, never as a first resort.

### Visible Version, Commit & UTC Timestamp Label
- [ ] Inject semantic version, short Git SHA, and UTC build timestamp at build time.
- [ ] Show them on an About/Settings screen with a link to the matching GitHub release/tag or commit.

### Repository Documentation (`README.md`, `AGENTS.md`, `RELEASE.md`)
- [ ] **`README.md`:** overview, screenshots, install links, build/run/test commands, architecture summary.
- [ ] **`AGENTS.md`:** stack conventions, module layout, commands, test rules, and release/security guardrails for AI agents.
- [ ] **`RELEASE.md`:** versioning, changelog, pre-release checks (tests, coverage, lint, secret scan, store assets), signing, staged rollout percentages, and rollback/halt procedure.

### Store Readiness & Distribution
- [ ] Complete the store listing (title, short/full description, localization), Data Safety / privacy nutrition labels, content rating, and an accurate privacy policy URL.
- [ ] Meet the current target API level requirement and declare foreground-service/photo-and-video/special permissions correctly.
- [ ] Plan testing tracks (internal → closed → open → production), a staged rollout, crash-rate monitoring, and a rollback (halt rollout) plan.
- [ ] Decide distribution channels (Play, F-Droid, GitHub Releases, enterprise MDM) and keep them consistent.

---

## 7. Tooling, Automation, Security & Privacy

### Linter, Formatter & Dependency Hygiene
- [ ] Use a version catalog (Gradle `libs.versions.toml`) and pin the Gradle wrapper, SDK, and NDK versions; commit lockfiles.
- [ ] Enable Android Lint (or platform equivalent) with `warningsAsErrors` (or a checked-in baseline that shrinks over time), ktlint/detekt/SwiftLint, and an auto-formatter verified in check-only mode in CI.
- [ ] Run code-duplication detection and a dependency vulnerability audit (Gradle dependency check, OWASP, Dependabot) in CI.

### `mise` with Useful Commands
- [ ] Pin Java/JDK, Android SDK/build tools, and `gitleaks` in `mise.toml`, and expose consistent tasks:
  - `mise run dev` / `mise run install` — build and install the debug variant on a device/emulator
  - `mise run build` — assemble the release build (minified, no debug flags)
  - `mise run lint` / `mise run format` / `mise run format:check`
  - `mise run dupes` — code duplication check
  - `mise run test` — unit + UI tests with ≥ 80% coverage enforcement
  - `mise run test:e2e` — instrumented tests on emulator/device
  - `mise run screenshots` — regenerate store screenshots
  - `mise run secrets` — `gitleaks` across history and workspace
  - `mise run check` — all pre-commit/CI checks in one command

### Mobile Security Hardening
- [ ] Configure a network security config: HTTPS only, no cleartext traffic, no user-added CAs in release; consider pinning only with a rotation plan.
- [ ] Set `android:exported` explicitly on every component and remove unneeded exported components, receivers, and providers.
- [ ] Use immutable `PendingIntent` flags, validate all incoming intents/deep links, and never trust extras from external senders.
- [ ] Harden WebViews (no untrusted JS bridge, disable file access, verify URLs) and avoid storing HTML/JS in assets when a native screen is safer.
- [ ] Exclude secrets from backups and `dumpsys`-visible state; consider screenshot protection for sensitive screens.
- [ ] Keep dependencies (including ad/analytics SDKs) minimal and audited.

### Privacy
- [ ] Telemetry and analytics are opt-in (or clearly disclosed with easy opt-out); collect the minimum, and document what leaves the device.
- [ ] Keep the Data Safety declaration accurate and remove SDKs that collect identifiers you do not need.

### CI with Gitleaks
- [ ] Run on every push/PR: lint, format check, duplication, unit + UI tests with coverage, instrumented tests on a managed emulator, release assembly, dependency audit, and **Gitleaks** (`gitleaks git --no-banner --redact`).
- [ ] Publish test reports, coverage, and the signed/unsigned artifacts downloadably from CI.
