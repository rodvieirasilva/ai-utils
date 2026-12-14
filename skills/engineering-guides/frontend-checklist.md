# Frontend Engineering Guide & Checklist

Technology-agnostic standards and reminders for **creating new frontend projects** and **auditing or modernizing existing ones**.

> **How to use this guide**
> - **New project:** Walk through each section during initial setup so foundations (theming, i18n, testing, CI, release metadata) are baked in from day one.
> - **Existing project:** Use the checkboxes to audit gaps, prioritize modernization tasks, and verify production readiness.

---

## 1. Architecture & Code Organization

### Split Service / Business Rules from UI
- [ ] Keep domain logic, validation, state orchestration, data mapping, and API/storage clients separate from UI components.
- [ ] UI components should focus on rendering state and emitting user intents; business rules should live in plain, framework-independent modules (`services/`, `domain/`, `lib/`, etc.).
- [ ] Ensure business/service logic can be unit-tested without mounting a DOM or framework runtime.

### Avoid Large Files
- [ ] Keep files small, cohesive, and single-purpose; split files proactively when they grow hard to scan (as a rule of thumb, review anything over ~200–300 lines).
- [ ] Extract complex sub-views, hooks/composables, formatters, constants, and styles into dedicated modules.

### Avoid Long Inline Strings
- [ ] Never embed large text blocks, templates, SQL/GraphQL queries, prompts, mock payloads, or raw SVG/HTML blobs as long inline strings in source code.
- [ ] Store long content in external files (`.md`, `.txt`, `.json`, `.svg`, `.html`, etc.) and import or load them as-is.

### Parameterize Configurable Constants
- [ ] For any constant that can reasonably act as an optional parameter (API URLs, timeouts, retry counts, page sizes, feature flags, thresholds, external links), expose it via a **config file, function parameter, or environment variable** with a sensible default instead of hardcoding it.
- [ ] Centralize configuration parsing and validation in a single config module and document all supported environment variables in `.env.example`.

### Design System & Components
- [ ] Define a foundational **design system** with semantic tokens for colors, typography, spacing, border radii, shadows/elevation, z-index layers, and motion/transitions.
- [ ] Build reusable, composable **UI components** with clear prop/API contracts rather than repeating ad-hoc markup and styles.
- [ ] Account for all component states: default, hover, focus-visible, active, disabled, loading, empty, and error.

### URL as Source of Truth
- [ ] Sync shareable UI state (search queries, filters, sort order, pagination, active tabs) with URL query parameters so views are bookmarkable, reload-safe, and support browser Back/Forward navigation naturally.

---

## 2. UX, Responsive Design & Theming

### Accessibility (a11y)
- [ ] Target **WCAG 2.1 AA** (or higher) across all interactive flows.
- [ ] Use semantic HTML elements first (`<button>`, `<nav>`, `<main>`, `<label>`, `<dialog>`); add ARIA attributes only when native semantics are insufficient.
- [ ] Guarantee full keyboard navigation (`Tab`, `Shift+Tab`, `Enter`, `Space`, `Escape`, arrow keys where appropriate) with visible focus indicators and proper focus trapping/restoration in modals and drawers.
- [ ] Maintain sufficient color contrast for text, icons, and interactive states in every theme.
- [ ] Respect `prefers-reduced-motion` for animations and transitions.
- [ ] Provide meaningful `alt` text for informative images and mark decorative graphics with `alt=""` / `aria-hidden="true"`.

### Phone & Tablet Compatibility
- [ ] Design mobile-first and verify layouts across phone, tablet (portrait & landscape), and desktop breakpoints.
- [ ] Ensure interactive touch targets meet minimum size guidelines (at least `44×44px`).
- [ ] Handle mobile viewport quirks properly (`dvh`/`svh`, virtual keyboard behavior, notch/home-indicator `env(safe-area-inset-*)`, and no unintended horizontal overflow).
- [ ] Support both pointer/mouse and touch interactions without relying solely on hover states.

### Dark & Light Mode
- [ ] Support both **light** and **dark** themes using semantic design tokens (never hardcoded hex colors scattered in components).
- [ ] Default to the user's OS preference (`prefers-color-scheme`) while allowing a persisted manual override (Light / Dark / System).
- [ ] Apply the resolved theme before first paint to prevent a flash of the wrong theme (FOUC).

### Localization (i18n / l10n)
- [ ] Externalize all user-facing copy into locale resource files—avoid hardcoded UI strings in code.
- [ ] Format dates, times, numbers, percentages, and currencies using locale-aware APIs (`Intl.*`).
- [ ] Support pluralization, interpolation, and graceful fallback to a default locale.
- [ ] Use logical CSS properties (`margin-inline`, `padding-block`, `inset-inline-start`) so layouts adapt cleanly to RTL languages when needed.

### App-Ready (PWA / Installable / Native Wrapper)
- [ ] If the product can function as an app, ship a valid **Web App Manifest** (`manifest.webmanifest` / `manifest.json`) with `name`, `short_name`, `start_url`, `display`, `theme_color`, `background_color`, and maskable icons.
- [ ] Add offline support or a clean offline fallback page via a service worker when appropriate.
- [ ] Keep platform-specific APIs behind thin adapters so the frontend can be packaged as a PWA or wrapped (e.g., Capacitor, Tauri, Electron) without rewriting UI code.

### Forms & Input UX
- [ ] Pair client-side and server-side validation with clear, accessible inline error messages (`aria-invalid`, `aria-describedby`).
- [ ] Set semantic `input` types, `inputmode`, and `autocomplete` attributes for optimal mobile keyboards and password-manager/autofill support.
- [ ] Guard against double-submission (idempotent actions / disabled submit states) and warn before discarding unsaved form changes.

### Error Handling & Resilience
- [ ] Wrap major views and widgets in error boundaries / crash fallbacks so a localized failure never white-screens the entire app.
- [ ] Handle network failures gracefully with configurable timeouts, retries/backoff, clear offline indicators, and dedicated `404` / `500` views.
- [ ] Report unhandled client errors with privacy-safe, PII-scrubbed telemetry when error tracking is enabled.

### Structured Logging & Log Levels
- [ ] Route client logs through a thin logger wrapper instead of raw `console.log` calls so formatting, filtering, and transports are centralized.
- [ ] Support configurable **log levels** (`silent`, `error`, `warn`, `info`, `debug`) driven by an env var/config parameter (defaulting to `warn`/`error` in production) with an easy opt-in `debug` toggle for troubleshooting issues.
- [ ] Include structured context (module/feature name, action, correlation/request ID) and never log secrets, tokens, or PII.
- [ ] Keep the browser console clean during normal operation—investigate and resolve all unexpected warnings, errors, deprecations, and uncaught exceptions.

### Correlation Context (MDC) & Metrics
- [ ] Keep an ambient context in one module (MDC-style) - `request_id`/`trace_id` read from response headers (`X-Request-Id`, `traceparent`), `route`, `action`, anonymous `session_id`, and an internal `user_id` - and attach it to every log, error report and analytics event.
- [ ] Inject the context into `fetch`/HTTP wrappers automatically (outgoing `X-Request-Id`), and include it in error boundary reports so a client error can be joined with server logs.
- [ ] Never put e-mail, name, token or message content in the context; use internal IDs and redact payloads.
- [ ] Collect **Web Vitals** (LCP, INP, CLS, TTFB) with the same context, sample in production, and respect user opt-out / consent.
- [ ] Track product metrics (route views, errors by route, API latency percentiles) with bounded, low-cardinality labels - no raw IDs or URLs with query strings.
- [ ] Forward frontend errors and metrics to one backend/telemetry endpoint that stores them with the correlation ID, so a support ticket can be traced end to end.

---

## 3. Assets, Branding & Media

### Icons & Favicons
- [ ] Provide a complete favicon set: scalable `favicon.svg`, fallback `favicon.ico`, PNG favicons (`favicon.png`, `32×32`, `192×192`, `512×512`), and `apple-touch-icon.png` (`180×180`).
- [ ] Include a standard project icon PNG (e.g., `assets/icon.png` or `public/favicon.png`) so developer tools and IDEs can auto-detect the repository icon.

### Open Graph (OG) & Social Preview Images
- [ ] Provide properly sized OG images (e.g., `1200×630` PNG/JPG) with `og:title`, `og:description`, `og:image`, `og:url`, `og:type`, and Twitter/X Card meta tags (`twitter:card`, `twitter:image`).
- [ ] Generate dynamic or per-route OG images for content-heavy sites when helpful.

### Automated Screenshots & GIF Generator
- [ ] Include a script or `mise` task to capture reproducible **screenshots** (desktop, tablet, mobile; light & dark themes) and **demo GIFs** (e.g., via Playwright + `ffmpeg`/`gifski`).
- [ ] Use generated media to keep `README.md`, documentation, release notes, and PR descriptions visually up to date.

---

## 4. Discoverability, SEO & AI Readiness

### SEO Principles
- [ ] Set unique, descriptive `<title>` and `<meta name="description">` tags per route, plus canonical URLs (`<link rel="canonical">`).
- [ ] Maintain a clean heading hierarchy (one `<h1>` per page, logical `<h2>`–`<h6>` nesting) and crawlable, descriptive URLs.
- [ ] Add structured data (JSON-LD / Schema.org) where relevant.
- [ ] Optimize Core Web Vitals (LCP, INP, CLS): preload critical assets, specify image dimensions, lazy-load offscreen media, and avoid layout shifts.

### `robots.txt`
- [ ] Serve `/robots.txt` with explicit crawl rules and a pointer to `Sitemap: https://<domain>/sitemap.xml`.
- [ ] Block indexing (`Disallow: /` and/or `X-Robots-Tag: noindex`) on staging, preview, and non-production deployments.

### `sitemap.xml`
- [ ] Serve an up-to-date `/sitemap.xml` covering all public, indexable routes (auto-generated at build or request time so it never drifts).

### `llms.txt`
- [ ] Serve `/llms.txt` (and optionally `/llms-full.txt`) at the site root with a concise, Markdown-formatted overview of the site, key pages, and documentation links so LLMs and AI agents can consume it reliably.

### WebMCP
- [ ] Where browser-based AI agent interaction is valuable, expose structured, well-documented tools via **WebMCP** (`navigator.modelContext` / WebMCP conventions) with strict input schemas, predictable outputs, and safe user-consent boundaries.

---

## 5. Testing Strategy & Complete Test Catalog

### Test IDs (Stripped in Release Builds)
- [ ] Prefer accessible queries (`getByRole`, `getByLabelText`) first; add stable test IDs (`data-testid` or equivalent) where semantic queries are ambiguous or brittle.
- [ ] **Strip all test IDs from the final production/release build** via a build/compiler transform so production HTML stays clean and minimal.

### Core Test Pyramid & Coverage (≥ 80% Minimum)
- [ ] **Unit tests:** Fast, isolated tests for pure functions, service/business rules, utilities, parsers, and state reducers.
- [ ] **Integration tests:** Verify multiple modules working together (e.g., UI + state + mocked API/storage layer, routing, form submission flows).
- [ ] **End-to-End (E2E) tests:** Exercise critical user journeys in a real browser against a running build (auth, core CRUD, checkout/key actions, navigation), and **fail automatically on unexpected browser `console.error`, `console.warn`, or uncaught `pageerror` events**.
- [ ] **Coverage threshold (≥ 80%):** Enforce a minimum **80% code coverage** threshold (lines, statements, branches, and functions) in the test runner and CI, prioritizing meaningful behavioral assertions over trivial coverage padding.

### Enumeration of All Achievable Frontend Test Types

Use this catalog to decide which test layers fit the project's risk profile:

| Test Type | What It Verifies | Typical Scope / Trigger |
| :--- | :--- | :--- |
| **Static Analysis, Formatting & Duplication** | Syntax, lint rules, formatting compliance, strict types, dead code, code duplication | Every save & CI |
| **Unit Tests** | Pure functions, domain/service rules, formatters, validators | Every commit & CI |
| **Component Tests** | Isolated UI components: rendering, props, events, states | Every commit & CI |
| **Integration Tests** | Multi-component flows, state management, mocked API/router interactions | Every PR & CI |
| **End-to-End (E2E) Tests** | Full user journeys in real browsers (desktop & mobile viewports) | PR / pre-release |
| **Visual Regression Tests** | Unintended pixel/layout/theme diffs across components or pages | PR / nightly |
| **Accessibility (a11y) Tests** | Automated axe/WCAG checks + keyboard & screen-reader audits | PR & CI |
| **Contract / API Schema Tests** | Frontend expectations match backend OpenAPI/GraphQL/JSON schemas | PR & CI |
| **Cross-Browser & Device Tests** | Compatibility across Chromium, Firefox, WebKit, phone & tablet viewports | Pre-release / nightly |
| **Performance, CPU, Memory & Re-Render Tests** | Bundle size budgets, LCP/INP/CLS, Lighthouse scores, excessive re-render detection, long main-thread tasks, heap/memory leak checks | PR / pre-release |
| **Localization (i18n) & RTL Tests** | Missing translation keys, text overflow/truncation, RTL mirroring | PR / pre-release |
| **Offline & PWA Tests** | Service worker caching, offline fallback, manifest validity | Pre-release |
| **Security & Secret Scanning** | Dependency vulnerabilities (audit), CSP/XSS hygiene, Gitleaks | Every commit & CI |
| **Smoke / Synthetic Tests** | Post-deploy health checks against live production endpoints | Post-deploy / scheduled |
| **Mutation Tests** | Test suite quality by introducing small code mutations and checking kills | Periodic / critical logic |

---

## 6. Build, Performance, Release & Traceability

### Release Build Minification (Without Test IDs)
- [ ] Minify JS, CSS, and HTML in production builds; enable tree-shaking, code splitting, and asset compression (Brotli/Gzip).
- [ ] Verify `data-testid` attributes are stripped in the final release artifact (add a CI check or grep assertion against the built output).
- [ ] Configure source maps intentionally (e.g., hidden/uploaded to error tracking rather than exposing internals if undesired).

### Performance, Resource & Common Pitfall Hygiene
- [ ] Enforce explicit JS and CSS bundle size budgets in CI to catch regressions early.
- [ ] Serve modern responsive media (`AVIF`/`WebP`, `srcset`/`sizes`, `loading="lazy"` for offscreen images), subset web fonts with `font-display: swap`, and use route-level code splitting.
- [ ] **Avoid N+1 network waterfalls:** batch or use aggregated backend endpoints, deduplicate/cache queries, and never fire per-row API requests inside list-item loops.
- [ ] **Prevent excessive re-rendering & common runtime pitfalls:** avoid unstable object/callback references causing render cascades, virtualize large lists, cancel stale async requests (`AbortController`) to prevent race conditions, and clean up timers, event listeners, and subscriptions on unmount.
- [ ] **Monitor CPU & memory usage:** profile and test for memory leaks (detached DOM nodes, growing heap across route transitions) and high-CPU main-thread blocking (long tasks > 50ms) so the app stays responsive on lower-end devices.

### Visible Version, Commit & UTC Timestamp Label
- [ ] Inject build metadata at build time: **semantic version** (e.g., `v1.2.3`), **short Git commit SHA** (e.g., `a1b2c3d`), and **UTC build timestamp** (ISO-8601, e.g., `2026-12-10T10:00:00Z`).
- [ ] Display a subtle, visible label (e.g., in the footer, settings, or about dialog) showing version, commit, and UTC timestamp.
- [ ] Link the label directly to the corresponding **GitHub release/tag or commit URL** (e.g., `https://github.com/<owner>/<repo>/releases/tag/v1.2.3` or `.../commit/<sha>`) for instant traceability.

### Repository Documentation (`README.md`, `AGENTS.md`, `RELEASE.md`)
- [ ] **`README.md`:** Provide a clear project overview, setup/quick-start (`mise` commands), screenshots/demo GIFs, and links to live docs or related posts.
- [ ] **`AGENTS.md`:** Document stack conventions, repository layout, essential commands, coding/testing rules, and security guardrails so AI coding agents work reliably in the repo.
- [ ] **`RELEASE.md`:** Document the exact release process:
  - Versioning strategy (e.g., SemVer) and changelog updates
  - Pre-release verification checklist (tests, a11y, bundle check, test-ID strip check, secret scan)
  - Tagging, build/deploy steps, and post-deploy smoke verification
  - Rollback procedure

---

## 7. Tooling, Automation, Security & Privacy

### Frontend Security & Privacy Hygiene
- [ ] Configure a strict **Content Security Policy (CSP)** and security headers (`X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`, etc.).
- [ ] Keep rendering XSS-safe (avoid unsanitized raw HTML injection), add `rel="noopener noreferrer"` on external `target="_blank"` links, and never store secrets or sensitive tokens in `localStorage`/`sessionStorage`.
- [ ] Commit lockfiles and run automated dependency vulnerability audits (e.g., CI audit + Dependabot/Renovate).
- [ ] Minimize third-party scripts, load non-critical scripts asynchronously, and respect user privacy/consent before loading analytics or trackers.

### Linter, Formatter & Code Duplication Check
- [ ] **Linter:** Configure a strict linter for code, styles, and accessibility rules; treat warnings seriously and run on every commit/CI.
- [ ] **Formatter:** Enforce an opinionated auto-formatter so code style is consistent across contributors and verified in check-only mode in CI.
- [ ] **Code duplication check:** Run automated copy-paste / clone detection (e.g., `jscpd` or equivalent) with a strict threshold to catch duplicated logic or UI markup early and encourage shared helpers/components.

### `mise` with Useful Commands
- [ ] Pin runtime and CLI tool versions in `mise.toml` (Node/Bun/Deno, `gitleaks`, etc.) so every developer and CI runner uses identical versions.
- [ ] Expose consistent, discoverable tasks in `mise.toml`, for example:
  - `mise run dev` — start local dev server
  - `mise run build` — create minified production build (without test IDs)
  - `mise run lint` — run linter and type checks
  - `mise run format` — auto-format code (and `format:check` for CI)
  - `mise run dupes` — run code duplication / copy-paste detection
  - `mise run test` — run unit + integration tests with ≥ 80% coverage enforcement
  - `mise run test:e2e` — run end-to-end tests
  - `mise run test:a11y` — run accessibility checks
  - `mise run secrets` — run `gitleaks` across git history and workspace
  - `mise run media` — generate updated screenshots and demo GIFs
  - `mise run check` — run all pre-commit/CI checks in one command

### CI with Gitleaks
- [ ] Configure CI (e.g., GitHub Actions) to run on every push and pull request:
  - Linter, formatter check, type-check, and code duplication check
  - Unit & integration tests enforcing the **≥ 80% coverage** threshold
  - Production build verification (including verifying test IDs are stripped and bundle budgets pass)
  - **Gitleaks** secret scanning (`gitleaks git --no-banner --redact`) on full history and PR diffs
- [ ] Never commit API keys, tokens, `.env` files, or credentials; document required environment variables in `.env.example`.
