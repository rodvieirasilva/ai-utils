# Backend Engineering Guide & Checklist

Technology-agnostic standards and reminders for **creating new backend services/APIs** and **auditing or modernizing existing ones**.

> **How to use this guide**
> - **New project:** Walk through each section during initial setup so architecture, security, observability, testing, CI, and release traceability are built in from day one.
> - **Existing project:** Use the checkboxes to audit gaps, prioritize modernization tasks, and verify production readiness.

---

## 1. Architecture & Code Organization

### Split Service / Business Rules from Transport & Infrastructure
- [ ] Keep domain logic, validation, and business rules separate from HTTP/gRPC/queue handlers and database/storage adapters (hexagonal / clean architecture).
- [ ] Controllers/handlers should only parse input, invoke service/domain functions, and format responses.
- [ ] Ensure core business rules can be unit-tested without starting an HTTP server, message broker, or database.

### Avoid Large Files
- [ ] Keep files small, cohesive, and single-purpose; split files proactively when they grow hard to scan (as a rule of thumb, review anything over ~200–300 lines).
- [ ] Separate routes/handlers, services, repositories, schemas/DTOs, middleware, and utilities into dedicated modules.

### Avoid Long Inline Strings
- [ ] Never embed large SQL queries, HTML email templates, prompts, JSON schemas, or mock payloads as long inline strings in source code.
- [ ] Store long content in external files (`.sql`, `.md`, `.txt`, `.json`, `.html`, etc.) and load or embed them cleanly.

### Parameterize Configurable Constants
- [ ] For any constant that can reasonably act as an optional parameter (ports, timeouts, retry counts, pool sizes, rate limits, page sizes, feature flags, external URLs, log levels), expose it via **config files, parameters, or environment variables** with sensible defaults.
- [ ] Centralize configuration parsing and fail-fast schema validation at startup, and document all supported environment variables in `.env.example`.

---

## 2. API Design, Contracts & AI Readiness

### API Standards & Contracts
- [ ] Version public APIs explicitly (URL path or header versioning) and maintain backward compatibility within a major version.
- [ ] Validate all incoming payloads, headers, and query parameters against strict schemas at the boundary.
- [ ] Return consistent, structured error responses (e.g., RFC 9457 Problem Details) with stable error codes—never leak stack traces or internal details in production.
- [ ] Standardize pagination, filtering, sorting, and idempotency keys (`Idempotency-Key`) for mutating endpoints.
- [ ] Design **frontend-friendly endpoints that avoid N+1 waterfalls** (provide batch, composite/aggregated, or field-projection/include endpoints and DataLoader-style batching so clients don't have to fire N follow-up requests per list item).
- [ ] Maintain committed, runnable **API request files** (e.g., `.http`, `.rest`, `hurl`, or Bruno collections) covering all endpoints for local testing, onboarding, and automated smoke/regression runs.
- [ ] Generate and serve **OpenAPI** specs (`/openapi.json` or `/openapi.yaml`) and interactive **Swagger UI** (or Scalar/Redoc) documentation (e.g., `/docs` or `/swagger`) directly from or validated against code—auth-gated in production if the API is private.

### AI & Agent Readiness (MCP Server & Skill Setup)
- [ ] Serve `/llms.txt` (or link to machine-readable OpenAPI docs) for public developer APIs so LLMs and coding agents can discover endpoints accurately.
- [ ] **Dual-mode MCP server:** If the API backend can also serve as an **MCP server** (e.g., Streamable HTTP endpoint backed by the same service layer), expose well-scoped, authenticated tools with strict JSON Schemas, tool annotations (`readOnlyHint`, `destructiveHint`, `idempotentHint`, `dry_run`), compact paginated outputs, and Origin/DNS-rebinding protection—so MCP-capable agents can use it directly without needing a skill.
- [ ] **Agent skill setup (`SKILL.md`):** Ship a portable `SKILL.md` documenting how to authenticate and call the API (key endpoints, OpenAPI/Swagger URLs, request/response examples, error handling) so agents using skills instead of MCP can integrate seamlessly.

---

## 3. Data, Persistence & Background Jobs

### Database & Migrations
- [ ] Manage all schema changes via versioned, repeatable, and reversible **migrations** (never ad-hoc manual edits in production).
- [ ] Always use parameterized queries / prepared statements—never concatenate untrusted input into queries.
- [ ] Configure connection pooling, query timeouts, and appropriate indexes; prevent N+1 query patterns.
- [ ] Use transactions and optimistic/pessimistic locking where concurrent writes can corrupt state.
- [ ] Define backup, point-in-time recovery, and data retention/archival policies.

### Async Workers & Queues
- [ ] Make background jobs idempotent and safe to retry with exponential backoff + jitter.
- [ ] Configure dead-letter queues (DLQs) and alerting for repeatedly failing jobs.

---

## 4. Reliability, Observability & Logging

### Health & Graceful Lifecycle
- [ ] Expose lightweight liveness (`/healthz`) and dependency-aware readiness (`/readyz`) endpoints.
- [ ] Handle `SIGTERM` / `SIGINT` for graceful shutdown: stop accepting new traffic, drain in-flight requests/jobs within a configurable timeout, and close DB/queue connections cleanly.
- [ ] Apply explicit timeouts, retries with backoff/jitter, and circuit breakers on all outbound network calls.

### Structured Logging & Log Levels
- [ ] Emit structured logs (e.g., JSON in production, readable pretty format in local dev) through a centralized logger—never raw `print`/`console.log`.
- [ ] Support configurable **log levels** (`silent`, `error`, `warn`, `info`, `debug`, `trace`) via env var/config (defaulting to `info` or `warn` in production). When `debug` mode is enabled, emit deep diagnostics where applicable (e.g., slow SQL queries, query execution plans/`EXPLAIN`, cache misses, and downstream timing breakdowns) without exposing them in production by default.
- [ ] Attach correlation/request IDs (`X-Request-Id` / trace ID) to every log line and propagate them across downstream calls.
- [ ] Scrub secrets, tokens, passwords, and PII from logs automatically.
- [ ] Keep runtime logs clean of unexpected warnings, deprecations, and unhandled promise/exception errors.

### MDC & Ambient Request Context
- [ ] Attach ambient context to every log line through an **MDC** (mapped diagnostic context / logger context): `request_id`, `trace_id`, `span_id`, `method`, normalized `route`, `status`, `duration_ms`, `user_id`, `account_id`/`tenant_id`, and `job_id` for workers.
- [ ] Set the MDC at the boundary (middleware/interceptor/handler wrapper) and clear/restore it in `finally`; pooled threads and reused tasks must never inherit a previous request's context.
- [ ] Propagate the context explicitly across async tasks, thread pools, queues and outbound calls (context snapshot, `traceparent` header, message headers) so a background job's logs still point back to the request that caused it.
- [ ] Emit one access log line per request with the same fields as the MDC plus status and latency, and make error logs carry the same ids + the exception.
- [ ] Use internal opaque IDs only - never CPF, e-mail, phone, tokens or raw payloads in the MDC; redact before injecting.
- [ ] Keep MDC keys stable and documented (a shared constant list, not ad-hoc strings per module).
- [ ] Expose an MDC switch/level (`MDC_FIELDS`, config) so operators can turn noisy fields off in production.

### Metrics & Tracing
- [ ] Expose standard metrics via a `/metrics` endpoint (Prometheus / OpenMetrics format, restricted to internal networks or auth-gated in production) and/or OpenTelemetry (OTLP) export.
- [ ] For small / homelab services monitored by StatLite, also expose a lightweight, zero-dependency `GET /statlite/metrics` (`statlite-metrics/v1`) JSON endpoint (private/internal only, excluded from its own request counters and rate limits) reporting `status`, optional `database_status`, `started_at`, monotonic HTTP `requests_total`/`responses_404_total`/`responses_4xx_total`/`responses_5xx_total`/`request_duration_seconds_total`, process CPU/memory, and optional host CPU/RAM/disk.
- [ ] Instrument **RED** metrics (request rate, error rate by status/code, latency histograms `p50`/`p95`/`p99` per route) and **USE** resource metrics (CPU, memory/heap, runtime/event-loop saturation, DB connection pool usage, queue depth).
- [ ] Track key domain and dependency metrics (cache hit/miss rate, outbound API latency/errors, background job throughput & failures).
- [ ] Add per-account/tenant/per-user metrics only with a **bounded** label set (or aggregate + exemplars), and link logs to metrics with exemplars carrying the `trace_id`.
- [ ] Keep metric labels **low-cardinality** (use normalized route templates like `/users/:id`, never raw IDs, tokens, or PII).
- [ ] Propagate distributed traces (e.g., OpenTelemetry / W3C `traceparent`) across HTTP, RPC, database, and queue boundaries.
- [ ] Alert on symptoms from these metrics (error rate, p99 latency, saturation), not on every log line.

---

## 5. Testing Strategy & Complete Test Catalog

### Core Test Pyramid & Coverage (≥ 80% Minimum)
- [ ] **Unit tests:** Fast, isolated tests for domain/service logic, validators, parsers, and pure helpers.
- [ ] **Integration tests:** Verify repositories, migrations, queues, and HTTP/RPC handlers against real or containerized dependencies.
- [ ] **End-to-End (E2E) tests:** Exercise critical multi-step API/workflow journeys against a running instance, failing on unexpected 5xx responses or unhandled error logs.
- [ ] **Coverage threshold (≥ 80%):** Enforce a minimum **80% code coverage** threshold (lines, statements, branches, and functions) in the test runner and CI, prioritizing meaningful behavioral assertions.

### Enumeration of All Achievable Backend Test Types

| Test Type | What It Verifies | Typical Scope / Trigger |
| :--- | :--- | :--- |
| **Static Analysis, Formatting & Duplication** | Syntax, lint rules, formatting, strict types, dead code, code duplication | Every save & CI |
| **Unit Tests** | Domain logic, service rules, validators, transformations | Every commit & CI |
| **Integration Tests** | DB queries, migrations, cache, queues, external client adapters | Every PR & CI |
| **Contract / Schema Tests** | API responses match OpenAPI/GraphQL/Protobuf contracts & consumer expectations | Every PR & CI |
| **End-to-End (E2E) & Request-File API Tests** | Full business flows & committed `.http`/Hurl/Bruno request collections across endpoints, auth, and persistence | PR / pre-release |
| **Migration & Rollback Tests** | Up/down database migrations apply cleanly on empty and populated schemas | PR / pre-release |
| **Concurrency & Race Tests** | Parallel writes, idempotency, locking, race detector checks | PR / nightly |
| **Log & Context Tests** | MDC fields present on every line, no cross-request leakage, redaction, log-to-metric exemplars | Every PR & CI |
| **Load, Stress, CPU & Memory Tests** | Throughput, latency SLOs, CPU hotspots, memory usage/leaks, unbounded caches, connection pool exhaustion | Pre-release / scheduled |
| **Chaos / Fault-Injection Tests** | Behavior under timeouts, dependency outages, partial failures | Pre-release / staging |
| **Security (SAST, DAST, Audit, Secrets)** | AuthZ bypasses, injection flaws, dependency CVEs, Gitleaks | Every commit & CI |
| **Smoke / Canary Tests** | Post-deploy health, version, and critical path checks in production | Post-deploy |
| **Mutation Tests** | Test suite strength against injected code mutations | Periodic / critical logic |

---

## 6. Build, Release & Traceability

### Optimized Release Artifacts
- [ ] Strip debug/test-only routes, fixtures, and dev dependencies from production builds and container images.
- [ ] Use minimal, pinned, non-root container images (multi-stage builds) with reproducible lockfiles.

### Visible Version, Commit & UTC Timestamp Metadata
- [ ] Inject build metadata at build time: **semantic version** (e.g., `v1.2.3`), **short Git commit SHA** (`a1b2c3d`), and **UTC build timestamp** (ISO-8601).
- [ ] Expose this metadata in startup logs and a version/health endpoint (e.g., `/version`), including the corresponding **GitHub release/tag or commit URL** (`https://github.com/<owner>/<repo>/releases/tag/v1.2.3`).

### Repository Documentation (`README.md`, `AGENTS.md`, `RELEASE.md`)
- [ ] **`README.md`:** Provide a clear service overview, local setup (`mise` commands), environment variables, API/Swagger doc links, and architecture summary.
- [ ] **`AGENTS.md`:** Document stack conventions, repository layout, essential commands, testing/migration rules, and security guardrails so AI coding agents work reliably in the repo.
- [ ] **`RELEASE.md`:** Document the exact release process:
  - Versioning strategy (SemVer) and changelog updates
  - Pre-release checks (tests, coverage ≥ 80%, migrations dry-run, secret scan, security audit)
  - Tagging, deployment, and post-deploy smoke verification
  - Rollback procedure (including database migration rollback strategy)

---

## 7. Tooling, Automation, Security & Privacy

### Backend Security & Privacy Hygiene
- [ ] Enforce least-privilege authentication and authorization (RBAC/ABAC) on every protected endpoint—fail closed by default.
- [ ] Encrypt sensitive data at rest, apply strict CORS, rate limiting, and request size limits, and handle trusted reverse-proxy headers (`X-Forwarded-Proto`, `X-Forwarded-For`) cleanly when TLS/SSL is terminated upstream.
- [ ] Never commit API keys, database credentials, private keys, or `.env` files; use secret managers or untracked local env files.
- [ ] Commit lockfiles and run automated dependency vulnerability audits in CI (e.g., Dependabot/Renovate).

### Linter, Formatter & Code Duplication Check
- [ ] **Linter:** Configure strict language/security linting rules and fail CI on errors.
- [ ] **Formatter:** Enforce an opinionated auto-formatter verified in check-only mode in CI.
- [ ] **Code duplication check:** Run automated copy-paste / clone detection (e.g., `jscpd` or equivalent) to keep shared logic DRY.

### `mise` with Useful Commands
- [ ] Pin runtime and CLI tool versions in `mise.toml` (language runtime, DB tools, `gitleaks`, etc.).
- [ ] Expose consistent tasks in `mise.toml`:
  - `mise run dev` — start local server with hot reload
  - `mise run build` — build optimized production artifact
  - `mise run lint` — run linter and type checks
  - `mise run format` — auto-format code (and `format:check` for CI)
  - `mise run dupes` — run code duplication check
  - `mise run test` — run unit + integration tests with ≥ 80% coverage enforcement
  - `mise run test:e2e` — run end-to-end API tests
  - `mise run migrate` — run local database migrations
  - `mise run secrets` — run `gitleaks` across git history and workspace
  - `mise run check` — run all pre-commit/CI checks in one command

### CI with Gitleaks
- [ ] Configure CI (e.g., GitHub Actions) on every push and pull request:
  - Linter, formatter check, type-check, and code duplication check
  - Unit & integration tests enforcing the **≥ 80% coverage** threshold
  - Production build & container/artifact verification
  - Dependency vulnerability audit and **Gitleaks** secret scanning (`gitleaks git --no-banner --redact`)
