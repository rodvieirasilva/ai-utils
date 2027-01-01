# Observability Engineering Guide & Checklist

Technology-agnostic standards for making a service **explainable after the fact**: logs, metrics, traces, frontend RUM and product analytics, all wired so they correlate - with a ready integration path for OpenObserve.

> **How to use this guide**
> - **New project:** decide the three signals (and RUM for web/mobile) before the first deploy, so instrumentation is part of the scaffold, not a retrofit.
> - **Existing project:** audit signal by signal. For every unchecked item choose: fix now, open an issue, or accept the risk with a one-line reason.
> - Pair it with `backend-checklist.md` (services), `frontend-checklist.md` (web), `cli-checklist.md` (CLIs), `tui-checklist.md` (TUIs), `mobile-app-checklist.md` (apps), `desktop-app-checklist.md` (desktop) and `bash-checklist.md` (scheduled jobs).
> - This is the single observability checklist: the topic guides keep their own code-level rules, but logging/metrics/tracing/analytics policy lives here - link to it instead of restating it.

---

## 1. Signal Design & Naming

- [ ] Give every service a stable `service.name`, a `deployment.environment.name` (`prd`, `stg`, `dev` - three letters each; `homelab` for the homelab projects), `service.version` (SemVer), `vcs.revision` (git SHA) and a build/release timestamp (UTC), attached to every signal. In the homelab the environment is always `homelab`. None of these are hardcoded constants: `env` comes from configuration (`--env` / `APP_ENV` / `DEPLOYMENT_ENVIRONMENT`, defaulting to a documented value per deploy), and `version`/`vcs.revision`/`release_datetime` are injected at build time (ldflags, buildinfo, generated file) - never typed by hand.
- [ ] Use OpenTelemetry semantic conventions as the canonical attribute names (`service.name`, `deployment.environment.name`, `service.version`, `host.name`, `http.request.method`, `http.response.status_code`, `url.path`, `db.system.name`) and map any legacy alias (`service`, `env`, `level`) to them in one place.
- [ ] Use one field vocabulary across logs, metrics and traces instead of per-signal synonyms; request-scoped fields live in the MDC (§3).
- [ ] Timestamps in UTC (ISO-8601 or epoch), never local time, and keep clocks synced (NTP) across hosts - skew silently breaks log/trace correlation. OpenObserve stores `_timestamp` in microseconds and accepts `_timestamp`/`@timestamp` as microseconds or RFC 3339.

---

## 2. Where the Signals Live by App Shape

| Shape | Primary evidence |
| :--- | :--- |
| Backend / API | request logs + RED metrics at `/metrics` + traces + `/healthz` `/readyz` |
| CLI (one-shot) | exit code + structured `stderr` logs + optional `--stats` summary; OTLP only for long-running commands |
| TUI | log file only (never the screen) + debug overlay (render time, queue depth); backend calls carry the correlation ids |
| Scheduled job / script | one structured summary line per run + counters emitted to the metrics backend (StatLite / OpenObserve) |
| Web frontend | RUM (errors, web vitals, user interactions) + `traceparent` to the backend |
| Mobile app | mobile RUM / crash reports + the same backend correlation |

- [ ] Pick the row that matches the artifact and make sure its "primary evidence" exists before adding anything else.

---

## 3. Structured Logs

- [ ] Log one JSON object per event per line; never unstructured `printf` in new code.
- [ ] Make the output configurable: level (`--log-level` / `LOG_LEVEL`), format (`json` for machines, `text` for humans), sink (stdout/stderr, file, or direct OTLP/HTTP to OpenObserve) and environment/version labels - all from configuration or build metadata, with sane defaults per environment.
- [ ] Support more than one sink when useful: a rotated file for offline debugging plus direct shipping to OpenObserve when it is reachable (the file is the fallback buffer, not the only path).
- [ ] When shipping directly to OpenObserve, keep it non-blocking: bounded buffer, drop-or-spill policy on backpressure, and a warning when the exporter falls behind - a logging backend must never stall the app.
- [ ] `message` is stable text ("payment failed"), context lives in fields (`order_id`, `amount`, `error`), so lines can be grouped and searched.
- [ ] Put an error's type, message and stack trace in fields of **one** entry; do not let a stack trace become dozens of separate lines.
- [ ] Redact centrally, never per call site: tokens, passwords, `Authorization` headers, cookies, private keys and personal-data payloads (policy in §9).
- [ ] Log at boundaries (request in/out, job start/end, outbound call, retry, decision), not on every internal line.
- [ ] Use levels honestly: `error` = someone must act, `warn` = degraded but handled, `info` = lifecycle, `debug` = off in production.
- [ ] Bound the file: rotation and retention, or a log shipper that owns it - an unbounded log file is a disk incident waiting to happen.
- [ ] Never let a write timeout or force-flush setting truncate a log line: buffer whole lines, or size the flush period above the slowest line.
- [ ] CLIs and TUIs: logs go to `stderr` or a log file - never into the data stream on `stdout`, and never onto a TUI screen (see `cli-checklist.md` and `tui-checklist.md`).

### Ambient Context (MDC)

- [ ] Keep one mapped diagnostic context per unit of work, starting with the request-scoped core - `request_id`, `trace_id`, `span_id`, `session_id`, `user_id`, `route` - and build every log line from it instead of passing fields around by hand.
- [ ] Extend the MDC with whatever the domain needs to explain an event, added at the boundary with a stable name: `service`, `env` (from config; `homelab` in the homelab), `version` (SemVer), `git_sha` (short/full SHA), `release_datetime` (UTC), `api_version`, `endpoint` (the handler called), `http_method`, `http_status`, `duration_ms`, `host`, `device_serial`, `app_build`, `job_id`, `tenant_id`. Read the build/platform ones from config/build info, never from constants in code; keep the list documented, not invented per log call.
- [ ] Every line has at least: `timestamp`, `level`, `service`, `env`, `message`, plus the MDC fields for request-scoped work.
- [ ] Populate the MDC at the boundary (HTTP middleware, CLI run start, TUI session, job start), and propagate it to threads, async tasks, child processes (environment) and outbound calls (`traceparent`, `X-Request-Id`).
- [ ] Clear or reset the MDC when the unit of work ends, so context never leaks into the next request or task.
- [ ] Never put secrets, tokens or raw personal data in the MDC - it is copied into every line, error report and crash dump.
- [ ] Flatten the MDC into top-level JSON fields (not one nested blob) so search facets and dashboards can index each field.
- [ ] Keep serial identifiers (device serial, install id) pseudonymous and low-sensitivity - hash them if they could identify a person in the wild.

---

## 4. Traces

- [ ] Instrument with OpenTelemetry (or an equivalent tracing API) and export over OTLP: one server span per request, child spans for outbound HTTP, database, queue and MCP calls.
- [ ] Propagate W3C `traceparent` from the edge (reverse proxy, load balancer) through every hop, including background jobs and message queues.
- [ ] Set span status on failure and attach the exception as a span event; never drop the error context between log and span.
- [ ] Correlate logs and traces by `trace_id`/`span_id` in both directions (log → trace, trace → logs); the MDC (§3) is the single source of those ids.
- [ ] Choose sampling deliberately (head sampling per service, or tail sampling in the collector) and document it.

---

## 5. Metrics

- [ ] Expose Prometheus text at `/metrics` (counters, gauges, histograms with meaningful buckets), or the `statlite-metrics/v1` JSON at `/statlite/metrics` for very small apps - see the StatLite note in `backend-checklist.md`.
- [ ] Instrument the RED signals per route: requests, errors, duration (histogram), plus in-flight requests.
- [ ] Export runtime/process metrics (CPU, RSS, heap, GC, open FDs, goroutines/threads) for free from the runtime you use.
- [ ] Instrument business events too: jobs succeeded/failed, messages sent, queue depth - not only HTTP.
- [ ] Keep label sets bounded and documented; never label a metric with user ids, request ids, file paths or raw URLs.
- [ ] Metric names are an API: stable, prefixed by service (`myservice_http_requests_total`), documented in the README. In OpenObserve the metric name *is* the stream name (`__name__`), so the prefix is what groups a service's metrics.
- [ ] Expose `/healthz` (liveness) and `/readyz` (readiness) - uptime checks and process supervisors depend on them.
- [ ] For short-lived commands do not fake a `/metrics` endpoint: the exit code is the metric, and an optional `--stats` summary or OTLP export covers durations, counts and retries.

---

## 6. Frontend RUM & Product Analytics (OpenObserve RUM)

For web frontends, use OpenObserve's own RUM instead of bolting on a separate analytics product.

- [ ] Install `@openobserve/browser-rum` and `@openobserve/browser-logs`; initialize both once in the app entry point.
- [ ] Get the RUM client token from **Data → Data sources → Real User Monitoring** in OpenObserve; inject it via env/build config, never hardcode or commit it.
- [ ] Pass the real context: `applicationId`, `clientToken`, `site` (host:port), `organizationIdentifier`, `service`, `env` (`homelab` in the homelab), `version` (SemVer; add the git SHA and release datetime via `setGlobalContextProperty`), `apiVersion: "v1"`, and `insecureHTTP: true` only for LAN HTTP. `env` and `version` come from the build/runtime config (Vite env, generated manifest), never literals in the source.
- [ ] Enable `trackUserInteractions` (clicks and form submissions), `trackResources` and `trackLongTasks` - that is what answers "which button do users press".
- [ ] Add explicit actions for the buttons that matter (`openobserveRum.addAction(name, context)`) with stable names (`click:refresh-dashboard`), and `addError` for handled errors that never reach the console.
- [ ] Call `startView(name)` on SPA route changes **only** when `trackViewsManually: true`; by default the SDK already tracks `pushState`/`replaceState`/`popstate`/`hashchange` - otherwise use `setViewName(name)` to rename the current view (calling `startView` on every route with automatic tracking creates duplicate views).
- [ ] Identify the user with a pseudonymous id (`setUser({ id, ...tags })`, `clearUser` on logout); never e-mail, name or document ids. Privacy rules in §9.
- [ ] Let the SDK own the session id (readable as `openobserveRum.getInternalContext()?.session_id`, 15 min inactivity timeout); call `setUser` at login and `clearUser` at logout so sessions split correctly, and attach the session id to any event you send yourself.
- [ ] Set global context once (`setGlobalContext` / `setGlobalContextProperty`: app version, site, device kind, feature flags) and per-event context on actions (`addAction("dashboard:refresh", { panel, range })`).
- [ ] Name custom events with a stable taxonomy - `area:action` (`tv:play`, `dashboard:refresh`) - and always send the same context keys for the same event.
- [ ] Keep `forwardErrorsToLogs: true` on `openobserveLogs.init()` (not on `openobserveRum.init`) so uncaught browser errors reach OpenObserve's `_rumlog` stream; the backend log stream is different - correlate by `service`/`trace_id`/session id. For handled errors, `openobserveRum.addError(error, context)` or `openobserveLogs.logger.error(message, context)`.
- [ ] Configure `allowedTracingUrls` (not `allowedTracingOrigins`) so a RUM action and its API request are one trace joined by `traceparent`; allow `traceparent, tracestate` (plus b3/datadog headers if used) in the backend's CORS `Access-Control-Allow-Headers`.
- [ ] Control consent and volume explicitly: `setTrackingConsent('granted' | 'not-granted')` (or the `trackingConsent` init option), `sessionSampleRate` (default 100), `sessionReplaySampleRate` (default 0), `telemetrySampleRate` (default 20), `excludedActivityUrls` and a `beforeSend` hook for scrubbing/dropping events.
- [ ] Gate replay deliberately: `startSessionReplayRecording()` / `stopSessionReplayRecording()` / `startSessionReplayRecording({ force: true })` on error paths; `defaultPrivacyLevel: 'mask-user-input' | 'mask'` (default `mask-user-input`) plus `data-o2-privacy="mask|hidden"` on sensitive elements (SDK >= 0.4.3). No replay without consent (policy in §9).
- [ ] Make the page CSP compatible: `connect-src` must include the OpenObserve `site`, and `worker-src blob:` is required for session replay.
- [ ] Know where data lands: RUM events in `_rumdata` (`source = 'browser'`), browser logs in `_rumlog`, replay in `_sessionreplay` - set retention/alerts on those streams.
- [ ] Pin the SDK version; use `@openobserve/browser-rum-slim` when you do not need session replay.
- [ ] Upload source maps from CI (`POST /api/{org}/sourcemaps`, tagged with the exact `service`/`env`/`version` of the SDK init) when your edition supports it - it is an **Enterprise** feature (needs a token with `sourcemaps` RBAC); on OSS, say so and keep minified traces in mind.
- [ ] Watch Core Web Vitals (LCP, INP, CLS, TTFB) from the RUM dashboard; treat them as regression signals, not vanity numbers.
- [ ] For Android/iOS/React Native apps, use the mobile RUM SDKs instead of the browser one: `@openobserve/mobile-react-native`, `ai.openobserve:o2-sdk-android-rum` or the iOS `OpenObserveRUM` package (all Beta; see the OpenObserve RUM mobile docs).

---

## 7. Error Traceability & Alerting

- [ ] Every error is traceable: which service/route, what failed, for which request (`request_id`, `trace_id`), affecting how many users.
- [ ] Group identical errors (type + top stack frame + route) so one issue is one row, not 500 events.
- [ ] Alert on new issues and on error-rate spikes - not on every occurrence.
- [ ] Every alert has a threshold, a cooldown/`for` window, a runbook line, and a recovery notification.
- [ ] Route alerts to a channel a human reads (the homelab WhatsApp gateway, e-mail) and test both firing and recovery.
- [ ] Dashboards link error → trace → log for the same request; if a person has to copy an id between three screens, automate one of the steps.

---

## 8. OpenObserve Integration (ready wiring)

- [ ] Prefer OTLP for new projects - OpenObserve's own recommendation: OTLP/HTTP on 4318 and OTLP/gRPC on 4317 are the collector/receiver defaults; OpenObserve itself listens on HTTP `5080` (`ZO_HTTP_PORT`) and gRPC `5081` (`ZO_GRPC_PORT`), and gRPC uses the `organization` and `stream-name` headers.
- [ ] Send OTLP over HTTP to the collector relay (`http://127.0.0.1:4318/v1/logs`, `/v1/metrics`, `/v1/traces`) or directly to `POST /api/{org}/v1/logs|v1/metrics|v1/traces`. For logs and traces, set the `stream-name` header (default stream is `default`; names allow letters, numbers, underscores and colons). In a collector `otlphttp` exporter the endpoint must have **no trailing slash**.
- [ ] For non-OTLP shippers: `POST /api/{org}/{stream}/_json` accepts a JSON array (or one object), `POST /api/{org}/{stream}/_multi` accepts JSON lines, and `POST /api/{org}/_bulk` is Elasticsearch-`_bulk`-compatible NDJSON. Splunk forwarders use `POST /services/collector` (or `/services/collector/event`) with `Authorization: Splunk <hec-token>` and no `/api/` segment; `POST /api/{org}/_hec` is the Basic-auth HEC variant where each event's `index` is the stream (`GET /services/collector/health` for health).
- [ ] Send Prometheus metrics by remote write to `POST /api/{org}/prometheus/api/v1/write` (`Content-Type: application/x-protobuf`, snappy-compressed; vmagent or any remote-write client does it).
- [ ] Use `org = default` for a small deployment: name log/trace streams predictably with the `stream-name` header (`<service>_logs`), prefix metric names by service (OpenObserve uses the metric name as the stream name), and send `deployment.environment.name = homelab`, so dashboards and retention can be automated.
- [ ] Authenticate with basic auth (user/password, `Authorization: Basic base64(user:password)`), an ingestion token (IAM → Ingestion Tokens, prefix `o2oi_`, sent as `-u "<token-name>:o2oi_..."`), or the RUM client token (`rum...`, from Data → Data sources → Real User Monitoring or `/api/{org}/rumtoken`). Keep credentials in the environment or a root-only file, never in the repo.
- [ ] Mind the ingestion window when shipping old logs (`ZO_INGEST_ALLOWED_UPTO`, default 5 hours - older records are dropped; `ZO_INGEST_ALLOWED_IN_FUTURE`, default 24 hours) and record shape limits (`ZO_COLS_PER_RECORD_LIMIT` 1000 in OSS, `ZO_INGEST_FLATTEN_LEVEL` 3).
- [ ] App RUM is enabled by the browser SDK init (§6) with the RUM client token - no server flag is needed. The server's `ZO_RUM_ENABLED` / `ZO_RUM_CLIENT_TOKEN` / `ZO_RUM_*` env vars only control RUM for the OpenObserve console's own UI.
- [ ] Keep dashboards and alert rules as JSON in git and apply them with a script - the UI is for exploring, the repo is the source of truth. Alert JSON exports omit the id and import always creates a new rule, so use `PUT /api/v2/{org}/alerts/{id}` (or the `o2` CLI / Terraform provider) for idempotent sync.
- [ ] If alerts must call a LAN/loopback webhook, remember OpenObserve's SSRF guard blocks private destinations by default: allow loopback with `ZO_SSRF_ALLOW_LOOPBACK=true` (homelab default) or private ranges with `ZO_SKIP_SSRF_CHECKS=true`.
- [ ] Give every dashboard a public link with frozen variable values when it is meant for a TV/Glance board, and verify it renders without login. Public dashboards are beta: `ZO_PUBLIC_DASHBOARD_ENABLED` (default true), need `ZO_DISK_CACHE_ENABLED`, max 10 links per dashboard / 50 panels per link, min refresh 60s, and only the configured "Default variable values" are used (viewers cannot change them).
- [ ] For log/trace correlation, map custom log field names in Settings → Organization Parameters → Log Details (Trace ID Field Name / Span ID Field Name); `trace_id`/`span_id` are the defaults.
- [ ] Self-monitor the observability stack (`/healthz` and `/metrics`, `ZO_PROMETHEUS_ENABLED` default true) and never ingest its own logs back into itself - a feedback loop eats the disk.
- [ ] Keep dashboard queries cheap for long ranges: raise histogram intervals, avoid huge text fields in tables and set per-stream **Max Query Range** or `ZO_DEFAULT_MAX_QUERY_RANGE_DAYS`.
- [ ] Remember §3's sink rule: shipping is the default, the file is the fallback.

---

## 9. Privacy, Retention & Cost

- [ ] Classify what you collect: operational telemetry vs. user behavior; collect the minimum that answers a real question.
- [ ] No personal data in logs or analytics: no e-mails, phone numbers, addresses, chat contents, or raw input text.
- [ ] Pseudonymize users (`user_id` random, not e-mail/CPF) and document the mapping outside the telemetry.
- [ ] Ask consent before any behavioral tracking or replay (`setTrackingConsent`), mask form inputs and personal content, and give an off switch.
- [ ] Set retention per signal as per-stream config in the backend - e.g. logs 14 days, metrics 30 days, traces 7 days, RUM (`_rumdata`, `_rumlog`, `_sessionreplay`) 7 days. In OpenObserve: Streams → Stream Details → Data Retention (days) or `ZO_COMPACT_DATA_RETENTION_DAYS` (default 3650, min 3, `0` = forever, and per-type values like `30,logs:21,metrics:180` are accepted).
- [ ] Give the backend a memory budget and a disk cap: in OpenObserve `ZO_MEMORY_BUDGET_PERCENT` (default 80, range 1-200; in the main source, not yet listed on the env-vars docs page), `ZO_COMPACT_FAST_MODE=false` (about half the memory), `ZO_MEMORY_CIRCUIT_BREAKER_ENABLED=false` / `ZO_MEMORY_CIRCUIT_BREAKER_RATIO=90`, `ZO_DISK_CACHE_MAX_SIZE` (default 50% of free disk). A homelab node is not a cloud data lake.
- [ ] Sample high-volume signals (RUM sessions, replay, spans) instead of deleting whole categories.
- [ ] Watch the disk: a log aggregator with default settings will happily fill a phone.

---

## 10. Testing the Telemetry

- [ ] Unit test the log redaction: a fake secret in a field never appears in the output.
- [ ] Integration test the request loop: one request produces one log line, one metric increment and one trace, sharing `trace_id` and `request_id`.
- [ ] Test error paths: an uncaught exception is visible with its stack trace and request context.
- [ ] Test the sink: with OpenObserve unreachable, the app keeps serving and logs the exporter problem instead of blocking or crashing.

---

## 11. Before Shipping

- [ ] Open the dashboards as a user would (public link, TV, phone browser) and confirm they are not empty.
- [ ] Fire one alert on purpose and confirm the notification and the recovery arrive.
- [ ] Re-read the collected fields and ask of each one: would this person be embarrassed to see it public?
