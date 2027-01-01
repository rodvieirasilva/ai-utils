# Observability Engineering Guide & Checklist

Technology-agnostic standards for making a service **explainable after the fact**: logs, metrics, traces, SLOs, dashboards, frontend RUM and product analytics, all wired so they correlate - plus an appendix with ready wiring for OpenObserve.

> **How to use this guide**
> - **New project:** decide the three signals (and RUM for web/mobile) before the first deploy, so instrumentation is part of the scaffold, not a retrofit.
> - **Existing project:** audit signal by signal. For every unchecked item choose: fix now, open an issue, or accept the risk with a one-line reason.
> - Pair it with `backend-checklist.md` (services), `frontend-checklist.md` (web), `cli-checklist.md` (CLIs), `tui-checklist.md` (TUIs), `mobile-app-checklist.md` (apps), `desktop-app-checklist.md` (desktop) and `bash-checklist.md` (scheduled jobs).
> - This is the single observability checklist: the topic guides keep their own code-level rules, but logging/metrics/tracing/analytics policy lives here - link to it instead of restating it.

---

## 1. Signal Design & Naming

- [ ] Give every service a stable `service.name`, a `deployment.environment.name` (`prd`, `stg`, `dev` - three letters each; `homelab` for the homelab projects), `service.version` (SemVer), `vcs.revision` (git SHA) and a build/release timestamp (UTC), attached to every signal. In the homelab the environment is always `homelab`. None of these are hardcoded constants: `env` comes from configuration (`--env` / `APP_ENV` / `DEPLOYMENT_ENVIRONMENT`, defaulting to a documented value per deploy), and `version`/`vcs.revision`/`release_datetime` are injected at build time (ldflags, buildinfo, generated file) - never typed by hand.
- [ ] Verify the emitted resource is not `unknown_service:*` (the OpenTelemetry fallback when `service.name` is unset) - set `OTEL_SERVICE_NAME` / `OTEL_RESOURCE_ATTRIBUTES` or the equivalent in the deployment.
- [ ] Use OpenTelemetry semantic conventions as the canonical attribute names (`service.name`, `deployment.environment.name`, `service.version`, `host.name`, `http.request.method`, `http.response.status_code`, `http.route`, `db.system.name`) and map any short alias (`service`, `env`, `level`) to them in one place (§3 MDC).
- [ ] Keep one event-name taxonomy for logs/analytics: backend events `domain.object.action` (`auth.login.failed`, `payment.charge.failed`), frontend RUM actions `area:action` (`dashboard:refresh`, `tv:play`); same event = same name and same context keys.
- [ ] Attribute names are lowercase and dot-namespaced (`error.type`, `session.id`, `user.id`), preferring standard attributes over custom ones.
- [ ] Timestamps in UTC (ISO-8601 or epoch), never local time, and keep clocks synced (NTP) across hosts - skew silently breaks log/trace correlation. OpenObserve stores `_timestamp` in microseconds and accepts `_timestamp`/`@timestamp` as microseconds or RFC 3339.

---

## 2. Where the Signals Live by App Shape

| Shape | Primary evidence |
| :--- | :--- |
| Backend / API | request logs + RED metrics at `/metrics` + traces + `/healthz` `/readyz` |
| CLI (one-shot) | exit code + structured `stderr` logs + optional `--stats` summary; OTLP only for long-running commands |
| TUI | log file only (never the screen) + debug overlay (render time, queue depth); backend calls carry the correlation ids |
| Scheduled job / script | one structured summary line per run + counters emitted to the metrics backend |
| Web frontend | RUM (errors, web vitals, user interactions) + `traceparent` to the backend |
| Mobile app | mobile RUM / crash reports + the same backend correlation |

- [ ] Pick the row that matches the artifact and make sure its "primary evidence" exists before adding anything else.

---

## 3. Structured Logs

- [ ] Log one JSON object per event per line - one line per event even when a stack trace is present; never unstructured `printf` in new code.
- [ ] Make the output configurable: level (`--log-level` / `LOG_LEVEL`), format (`json` for machines, `text` for humans), sink (stdout/stderr, file, or OTLP/HTTP to your telemetry backend) and environment/version labels - all from configuration or build metadata, with sane defaults per environment.
- [ ] Services default to stdout/stderr (12-Factor: the environment or collector owns routing, rotation and retention). Keep an optional rotated file for offline debugging / CLI / TUI, with bounded size and retention.
- [ ] Support more than one sink when useful: the rotated file as fallback buffer plus direct shipping when the backend is reachable.
- [ ] When shipping directly from the app, keep it non-blocking: bounded buffer, drop-or-spill policy on backpressure, and a warning when the exporter falls behind - a logging backend must never stall the app.
- [ ] Never concatenate untrusted input into the message; strip or reject CR/LF inside fields and cap each field/line length (log injection and log flooding).
- [ ] `message` is stable text ("payment failed"), context lives in fields (`order_id`, `amount`, `error`), so lines can be grouped and searched.
- [ ] An error is **one** record with the stable exception attributes: event name `exception` (or `<operation>.exception`), fields `exception.type`, `exception.message`, `exception.stacktrace` (one string, newlines escaped, never split across lines), severity `ERROR` for unhandled / `WARN` for handled, plus `trace_id`/`span_id`.
- [ ] Redact centrally, never per call site: tokens, passwords, `Authorization` headers, cookies, private keys and personal-data payloads (policy in §11).
- [ ] Log at boundaries (request in/out, job start/end, outbound call, retry, decision), not on every internal line.
- [ ] Use levels honestly: `error` = someone must act, `warn` = degraded but handled, `info` = lifecycle, `debug` = off in production.
- [ ] Never let a write timeout or force-flush setting truncate a log line: buffer whole lines, or size the flush period above the slowest line.
- [ ] CLIs and TUIs: logs go to `stderr` or a log file - never into the data stream on `stdout`, and never onto a TUI screen (see `cli-checklist.md` and `tui-checklist.md`).
- [ ] Log the security-relevant events too (authentication success/failure, authorization failure, input validation failure, admin action) - tamper-protected where it matters.

### Log Record Schema

- [ ] Shape every record like the OpenTelemetry Logs Data Model: `timestamp` and `observed_timestamp` (ingestion time, so skew and late events are detectable), `severity_text`, `severity_number`, `body`/`message`, resource fields (`service.name`, `deployment.environment.name`, `service.version`), attributes, `trace_id`, `span_id`, `trace_flags`, `event_name`.
- [ ] Every line has at least: `timestamp`, `level`, `service`, `env`, `message`, plus the MDC fields for request-scoped work.

### Ambient Context (MDC)

- [ ] Separate three vocabularies and don't mix them:
  - **Resource** (attached by the SDK/logger to every record): `service.name`, `service.version`, `deployment.environment.name`, `service.instance.id`, `host.name`.
  - **Request-scoped MDC**: `request_id`, `trace_id`, `span_id`, `session_id`, `user_id` (pseudonymous), `tenant_id`, `http.route`.
  - **Domain/event attributes**: documented per event.
- [ ] If the logger uses short aliases (`service`, `env`, `version`, `http_method`, `http_status`, `duration_ms`), keep one alias → semantic-convention table in the README and apply it uniformly - never use alias and canonical name for the same concept.
- [ ] Keep one mapped diagnostic context per unit of work, starting with the request-scoped core - `request_id`, `trace_id`, `span_id`, `session_id`, `user_id`, `route` - and build every log line from it instead of passing fields around by hand.
- [ ] Extend the MDC with whatever the domain needs to explain an event, added at the boundary with a stable name: `service`, `env` (from config; `homelab` in the homelab), `version` (SemVer), `git_sha` (short/full SHA), `release_datetime` (UTC), `api_version`, `endpoint` (the handler called), `http_method`, `http_status`, `duration_ms`, `host`, `device_serial`, `app_build`, `job_id`, `tenant_id`. Read the build/platform ones from config/build info, never from constants in code; keep the list documented, not invented per log call.
- [ ] Populate the MDC at the boundary (HTTP middleware, CLI run start, TUI session, job start), and propagate it to threads, async tasks, child processes (environment) and outbound calls (`traceparent`, `X-Request-Id`).
- [ ] Clear or reset the MDC when the unit of work ends, so context never leaks into the next request or task.
- [ ] Never put secrets, tokens or raw personal data in the MDC - it is copied into every line, error report and crash dump.
- [ ] Flatten the MDC into top-level JSON fields (not one nested blob) so search facets and dashboards can index each field.
- [ ] Keep serial identifiers (device serial, install id) pseudonymous and low-sensitivity - hash them if they could identify a person in the wild.

---

## 4. Traces

- [ ] Instrument with OpenTelemetry (or an equivalent tracing API) and export over OTLP: one server span per request, child spans for outbound HTTP, database, queue and MCP calls.
- [ ] Span names follow semantic conventions and are low-cardinality: HTTP `{method} {target}` using the route template (`HTTP GET /users/:id`), never the raw URI path; set `http.route` to the template.
- [ ] Set span status per semantic conventions: 5xx / transport failure → `Error`; SERVER 4xx → unset; CLIENT 4xx → `Error`.
- [ ] Record exceptions with the stable log conventions (`event_name: exception`, `exception.type`, `exception.message`, `exception.stacktrace`) carrying the span's `trace_id`/`span_id`. Span events / `RecordException` are deprecated (OTEP 4430); don't double-record the same error as both a log and a span event unless intentional.
- [ ] Propagate W3C `traceparent`/`tracestate` from the edge (reverse proxy, load balancer) through every hop, including background jobs and message queues (`TRACEPARENT`/`TRACESTATE`/`BAGGAGE` env carriers); never put secrets or PII in baggage, and strip it before third-party calls.
- [ ] Use span links for async/queue/batch handoffs instead of faking a parent-child relationship across a queue.
- [ ] Correlate logs and traces by `trace_id`/`span_id` in both directions (log → trace, trace → logs); the MDC (§3) is the single source of those ids.
- [ ] Sampling: `parentbased_always_on` for low volume; for high volume use consistent probability head sampling by trace ID (`parentbased_traceidratio`) and/or tail sampling in the Collector that keeps all errors and slow traces. Sample whole traces, never leave spans missing, and document the rate/policy (`OTEL_TRACES_SAMPLER`, `OTEL_TRACES_SAMPLER_ARG`).
- [ ] Use `BatchSpanProcessor` with an export timeout and bounded queue (`OTEL_BSP_MAX_QUEUE_SIZE`, `OTEL_BSP_EXPORT_TIMEOUT`); telemetry failures are logged and dropped, never block or crash the app.
- [ ] Do not create spans for health checks or `/metrics` scrapes (or drop them in the Collector).
- [ ] Every span carries the resource attributes (`service.name`, `deployment.environment.name`, `service.version`) and no PII or unbounded ids in attributes.

---

## 5. Metrics

- [ ] Expose Prometheus text at `/metrics` (counters, gauges, histograms with meaningful buckets), or the `statlite-metrics/v1` JSON at `/statlite/metrics` for very small apps - see the StatLite note in `backend-checklist.md`.
- [ ] Instrument RED per normalized route (`http.route`, never the raw path): request count, errors by status class, duration histogram in **seconds** (`http.server.request.duration` / Prometheus `myservice_http_request_duration_seconds`, with meaningful buckets - e.g. `0.005, 0.01, 0.025, 0.05, 0.075, 0.1, 0.25, 0.5, 0.75, 1, 2.5, 5, 7.5, 10`), plus in-flight requests (`http.server.active_requests`). Never milliseconds for metric durations; prefer native histograms when the backend supports them.
- [ ] Export runtime/process metrics (CPU, RSS, heap, GC, open FDs, goroutines/threads) for free from the runtime you use.
- [ ] Instrument business events too: jobs succeeded/failed, messages sent, queue depth - not only HTTP.
- [ ] Metric names are an API: prefix by service/domain, include the unit, use base units (seconds, bytes), document type/unit/labels in the README. In Prometheus text counters end in `_total`; OpenTelemetry instruments follow semconv names (e.g. `http.server.request.duration`, unit `s`) and must **not** append `_total` - let the Prometheus exporter translate.
- [ ] Every unique label combination is a new time series: keep labels to a small documented set (normalized `http.route`, method, status class - never raw path/URL, user id, request id, device serial or timestamp), estimate series = product of label cardinalities, and check the real series count before shipping (`count by (__name__)`). Unbounded dimensions belong in logs and traces.
- [ ] In OpenObserve the metric name *is* the stream name (`__name__`), so the service prefix is what groups a service's metrics.
- [ ] Expose `/healthz` (liveness: the process can answer; **must not** check downstream dependencies, or a database outage restarts every instance) and `/readyz` (readiness: dependencies reachable; returns 503 when not ready so the load balancer stops routing). Both have short timeouts, stable status codes, expose no secrets, and are excluded from RED metrics, request logs and traces (or logged at debug only).
- [ ] For short-lived commands do not fake a `/metrics` endpoint: the exit code is the metric, and an optional `--stats` summary or OTLP export covers durations, counts and retries.

### Synthetic Checks & Availability

- [ ] External synthetic check from outside the network on the public/critical endpoint: status code, body assertion, latency, DNS and TLS certificate expiry; alert on failures. Add a critical user-journey check (login → key page) when feasible.
- [ ] Scheduled jobs emit a `last_success_timestamp` gauge (or heartbeat) and alert on staleness - distinguish "no data" from zero, and alert on "No Data" where a signal should always exist.

---

## 6. SLIs, SLOs & Alert Quality

- [ ] Define 1-3 user-facing SLIs per service from RED signals (availability = good requests / all requests; latency = fraction under a threshold), with the SLO target, window and measurement written in the README.
- [ ] Alert on SLO burn rate with multiple windows, not raw thresholds. Starting table for a 99.9% SLO: page at **14.4x over 1 h + 5 m** (2% of budget) and **6x over 6 h + 30 m** (5%), ticket at **1x over 3 d + 6 h** (10%). A good rule of thumb is that the short window is 1/12 of the long window.
- [ ] Track the error budget and write the policy: when the budget is exhausted, feature work pauses until it recovers.
- [ ] Alert on symptoms (user-visible error rate, latency, saturation), never on every occurrence or every cause. Keep alerting simple and have good consoles to pinpoint causes.
- [ ] Nothing pages unless a human action is required; non-actionable information is a notification, never a page. Review alert history regularly and delete noisy alerts.
- [ ] Every alert has: a symptom-based condition, explicit threshold and `for` window, severity (page / ticket / notification), the metric that fired, dashboard link, runbook URL, dedupe/grouping/inhibition, optional silence window, and a recovery notification.
- [ ] Alert delivery must not depend on the infrastructure it monitors: for critical alerts use a path independent of the monitored service (and a second channel/tool where possible). Add a "No Data" alert for signals that should always exist.
- [ ] Test firing **and** recovery (including "No Data") for every alert; an untested alert is no alert.

---

## 7. Dashboards & Consoles

- [ ] One overview dashboard per user-facing service with the four golden signals - latency (p50/p95/p99, success vs error separated), traffic, errors, saturation - plus SLO/error-budget burn; diagnosis dashboards are one click away.
- [ ] Use RED for services (what users see) and USE (utilization, saturation, errors) for constrained resources (CPU, memory, disk, network). Alert from the symptom (RED/SLO) view.
- [ ] Every panel has a unit, a clear legend and a link to the related logs/traces; annotate deployments, restarts and incidents on the time axis so changes are visible on the graph.
- [ ] Be careful with stacked graphs - they hide data and mislead; turn stacking off unless it adds meaning.
- [ ] Use template variables for env/service/instance instead of copying dashboards; keep the dashboard JSON in git and apply it from the repo.
- [ ] Add a text panel with the dashboard purpose, owner and runbook link; describe non-obvious panels.
- [ ] Check the dashboard where it will actually be read (TV/wall board, phone browser) and confirm every panel has data, not "No Data".
- [ ] Every alert links directly to the dashboard/panel with the right time range.

---

## 8. Telemetry Pipeline (OpenTelemetry Collector)

- [ ] Configure the SDK through standard env vars (`OTEL_SERVICE_NAME`, `OTEL_RESOURCE_ATTRIBUTES`, `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_EXPORTER_OTLP_PROTOCOL`, `OTEL_TRACES_SAMPLER`, `OTEL_BSP_*`) so service identity, environment, version and sampling change without a rebuild.
- [ ] Put a Collector between apps and the backend: receivers → processors → exporters, all enabled under `service.pipelines`; validate the config in CI (`otelcol validate --config=<file>`).
- [ ] Put `memory_limiter` first in every pipeline with soft/hard limits; the receiver must retry when it refuses data or data is lost.
- [ ] Batch at exporter level (`sending_queue.batch`); the standalone `batch` processor is deprecated for traces, metrics and logs (since 2026-11-24) - use exporter batching, or `queue_batch` when batching before another processor is required.
- [ ] Tail sampling must see every span of a trace: route by trace ID to the same collector instance (load-balancing exporter), place `tail_sampling` after context-dependent processors, and size `decision_wait` (default 30s) / `num_traces` (default 50000) for memory. Always keep error and slow traces.
- [ ] Redact in the Collector as a backstop (`redaction`/`transform` processors with OTTL): allow-list or delete attributes, hash or mask values.
- [ ] Drop noise at the edge with `filter`: health checks, `/metrics` scrapes, noisy auto-instrumentation, debug logs. Use `file_storage` + `sending_queue.storage` when delivery through a backend outage matters.
- [ ] Monitor the pipeline itself: Collector internal metrics on `:8888/metrics` and stderr logs; alert on refused/dropped data; never route the Collector's own logs back into its own pipeline.
- [ ] Collector deployment pattern is deliberate: agent per host, gateway for central processing (tail sampling, redaction), and a scaling plan documented.

---

## 9. Frontend RUM & Product Analytics

- [ ] For web frontends, use one RUM/product-analytics SDK wired to the same backend as logs and traces instead of bolting on an unrelated analytics product (OpenObserve RUM wiring: Appendix A.1).
- [ ] Inject the RUM client token via env/build config, never hardcode or commit it. Only allow insecure transport on a trusted local network, never over the public internet.
- [ ] Enable user-interaction tracking (clicks and form submissions), resource tracking and long-task tracking - that is what answers "which button do users press".
- [ ] Add explicit actions for the buttons that matter with stable names from one taxonomy (`area:action`, e.g. `dashboard:refresh`, `tv:play`), and report handled errors that never reach the console.
- [ ] Identify the user with a pseudonymous id and non-sensitive tags only (`setUser({ id, ...tags })`); never e-mail, name or document ids. `clearUser` on logout.
- [ ] Let the SDK own the session id; call `setUser` at login and `clearUser` at logout so sessions split correctly, and attach the session id to any event you send yourself.
- [ ] Set global context once (app version, site, device kind, feature flags) and per-event context on actions (`addAction("dashboard:refresh", { panel, range })`).
- [ ] Name custom events with a stable taxonomy - `area:action` - and always send the same context keys for the same event.
- [ ] Keep the SDK's error-to-log forwarding on and know where errors land; the backend log stream is different - correlate by `service`/`trace_id`/session id.
- [ ] Configure the SDK's allowed tracing URLs so a RUM action and its API request are one trace joined by `traceparent`; allow `traceparent, tracestate` in the backend's CORS `Access-Control-Allow-Headers`.
- [ ] Control consent and volume explicitly: consent call/init option, session sample rate, replay sample rate, telemetry sample rate, excluded activity URLs and a `beforeSend` hook for scrubbing/dropping events.
- [ ] Gate replay deliberately; mask inputs and personal content by default (policy in §11). No replay without consent.
- [ ] Make the page CSP compatible with the SDK endpoint and with `worker-src blob:` if session replay is used.
- [ ] Pin the SDK version.
- [ ] Upload source maps from CI, tagged with the exact `service`/`env`/`version` of the SDK init, so minified stack traces are readable (backend support varies - in OpenObserve it is Enterprise-only, see Appendix A.1).
- [ ] Watch the Core Web Vitals - LCP (≤ 2.5 s), INP (≤ 200 ms), CLS (≤ 0.1) at the 75th percentile, segmented by mobile/desktop - plus TTFB/FCP as diagnostic Web Vitals; treat them as regression signals, not vanity numbers.
- [ ] For mobile apps, use the mobile RUM/crash SDKs and the same correlation ids as the backend.

---

## 10. Error Traceability, Alerting & Incidents

- [ ] Every error is traceable: which service/route, what failed, for which request (`request_id`, `trace_id`), affecting how many users.
- [ ] Group identical errors (type + top stack frame + route) so one issue is one row, not 500 events.
- [ ] Alert on new issues and on error-rate spikes - not on every occurrence.
- [ ] Route alerts to a channel a human reads (chat, e-mail, pager) and test both firing and recovery.
- [ ] Dashboards link error → trace → log for the same request; if a person has to copy an id between three screens, automate one of the steps.

### Runbooks & Postmortems

- [ ] Every alert links to a runbook containing: symptom, dashboard/query links, first checks, mitigation, rollback, escalation path and known false positives.
- [ ] Severity tiers and response expectations are defined: **page** (24/7, immediate human action), **ticket** (next business day), **notification** (no human action). Notifications never page.
- [ ] During an incident: assign an incident lead/comms owner, keep a timestamped timeline, and update status at a fixed cadence from facts, not hypotheses.
- [ ] Blameless postmortem for every user-visible incident: impact, timeline, root cause, detection gap, what went well, action items with owners and dates. Feed detection/runbook fixes back into this checklist.
- [ ] Practice failure: a game day / chaos experiment / replay of a past incident, and verify alert delivery and rollback still work.

---

## 11. Privacy, Consent & Retention

- [ ] Treat telemetry as production data: encrypt in transit and at rest, restrict who can read it, log access to it, and document where it is stored (region/residency) and for how long.
- [ ] No personal data in logs or analytics: no e-mails, phone numbers, addresses, chat contents, or raw input text.
- [ ] Use the OWASP "data to exclude" list as the minimum redaction baseline, not only tokens/passwords: source code, session identification values, access tokens, PII, URL userinfo and sensitive query parameters, sensitive form fields, database connection strings, encryption keys, bank/payment card data.
- [ ] Redact at the source (middleware/logger) and again in the pipeline; never rely on UI masking as the only control. Test nested objects, exception messages/stack traces, headers, cookies and URLs.
- [ ] Ask consent before any behavioral tracking or replay; record consent state/time; honor withdrawal by stopping collection (and deleting where required); offer an off switch; never record replay without consent; mask form inputs and personal content.
- [ ] Pseudonymize with a salted hash (`user_id` random, not e-mail/CPF) and never keep the identity mapping inside the telemetry system.
- [ ] Set retention per signal explicitly - e.g. logs 14 days, metrics 30 days, traces 7 days, RUM sessions 7 days - and verify the backend default is not years long (in OpenObserve the default is 3650 days, `ZO_COMPACT_DATA_RETENTION_DAYS`; per-stream retention overrides it - see Appendix A.3). Never keep data longer than the retention policy allows; know how to delete on request and handle backups.
- [ ] Give the backend a memory budget and a disk cap (OpenObserve knobs in Appendix A.3).
- [ ] Watch the disk: a log aggregator with default settings will happily fill the disk.

---

## 12. Cardinality & Cost Controls

- [ ] Write the ingest budget: events/s × bytes/event × 86,400 s × retention days × replicas. Set a daily byte budget per service/stream and alert when a stream exceeds it.
- [ ] Bound cardinality on every indexed dimension - metric labels, log stream labels, trace attributes, RUM dimensions. Estimate series = product of label value cardinalities and verify real series counts before shipping. Unbounded dimensions (user id, request id, raw URL, device serial) live in log/trace attributes, never in metric labels or stream labels.
- [ ] Sample at the source and at the Collector: head sampling for volume, tail sampling to keep errors and slow traces, sample RUM sessions/replay, restrict resource timing and console capture. Never blindly sample out all error evidence.
- [ ] Set per-signal/per-stream retention explicitly and confirm the backend default is not effectively "forever".
- [ ] Put quotas/rate limits on ingestion and alert on dropped/refused telemetry.
- [ ] Drop or aggregate before storage (`filter` processor; derive RED metrics from spans when you do not instrument metrics separately).
- [ ] Every retained field must answer a real question: no raw request/response bodies, no duplicate retention of the same data in two tiers.

---

## 13. Testing the Telemetry

- [ ] Contract-test metric names, types, units and label sets against a golden list; fail CI on silent rename.
- [ ] Validate every log line against the documented JSON schema (required fields, one line per event, no embedded newlines).
- [ ] Unit-test the log redaction: a fake secret in a field, nested object, exception message/stack trace, header, cookie or URL query never appears in the output.
- [ ] Integration test the request loop: one request produces one log line, one metric increment and one trace, sharing `trace_id` and `request_id`.
- [ ] Trace propagation test: an incoming `traceparent` yields the same trace_id in the server span, downstream spans and all log lines; browser CORS allows `traceparent`/`tracestate` (and exposes `X-Request-Id`/`traceparent` if the backend returns them).
- [ ] Validate the Collector config in CI (`otelcol validate --config=...`) and send synthetic traces/metrics/logs (e.g. `telemetrygen`) to prove pipeline, filtering and sampling behave as expected.
- [ ] Unit-test alert rules (e.g. `promtool test rules`) and test firing, recovery and "No Data" delivery.
- [ ] Test consent off: zero telemetry requests before consent is granted.
- [ ] Test the sink: with the telemetry backend unreachable/slow, the app keeps serving, the exporter logs the problem, the buffer is bounded, nothing blocks or crashes.
- [ ] Verify dashboards are non-empty as a user would see them (public link, TV, phone browser), and that source maps resolve a minified error when supported.

---

## 14. Before Shipping

- [ ] Open the dashboards as a user would (public link, TV, phone browser) and confirm they are not empty.
- [ ] Fire one alert on purpose and confirm the notification and the recovery arrive.
- [ ] Re-read the collected fields and ask of each one: would this person be embarrassed to see it public?

---

## Appendix A: OpenObserve Integration (ready wiring)

### A.1 Ingestion & wiring

- [ ] Prefer OTLP for new projects - OpenObserve's own recommendation: OTLP/HTTP on 4318 and OTLP/gRPC on 4317 are the collector/receiver defaults; OpenObserve itself listens on HTTP `5080` (`ZO_HTTP_PORT`) and gRPC `5081` (`ZO_GRPC_PORT`), and gRPC uses the `organization` and `stream-name` headers.
- [ ] Send OTLP over HTTP to the collector relay (`http://127.0.0.1:4318/v1/logs`, `/v1/metrics`, `/v1/traces`) or directly to `POST /api/{org}/v1/logs|v1/metrics|v1/traces`. For logs and traces, set the `stream-name` header (default stream is `default`; names allow letters, numbers, underscores and colons). In a collector `otlphttp` exporter the endpoint must have **no trailing slash**.
- [ ] For non-OTLP shippers: `POST /api/{org}/{stream}/_json` accepts a JSON array (or one object), `POST /api/{org}/{stream}/_multi` accepts JSON lines, and `POST /api/{org}/_bulk` is Elasticsearch-`_bulk`-compatible NDJSON. Splunk forwarders use `POST /services/collector` (or `/services/collector/event`) with `Authorization: Splunk <hec-token>` and no `/api/` segment (`GET /services/collector/health`); `POST /api/{org}/_hec` is the Basic-auth HEC variant where each event's `index` is the stream.
- [ ] Send Prometheus metrics by remote write to `POST /api/{org}/prometheus/api/v1/write` (`Content-Type: application/x-protobuf`, snappy-compressed; vmagent or any remote-write client does it).
- [ ] Use `org = default` for a small deployment: name log/trace streams predictably with the `stream-name` header (`<service>_logs`), prefix metric names by service (OpenObserve uses the metric name as the stream name), and send `deployment.environment.name = homelab`, so dashboards and retention can be automated.
- [ ] Authenticate with basic auth (user/password, `Authorization: Basic base64(user:password)`), an ingestion token (IAM → Ingestion Tokens, prefix `o2oi_`, sent as `-u "<token-name>:o2oi_..."`), or the RUM client token (`rum...`, from Data → Data sources → Real User Monitoring or `/api/{org}/rumtoken`). Keep credentials in the environment or a root-only file, never in the repo.
- [ ] Mind the ingestion window when shipping old logs (`ZO_INGEST_ALLOWED_UPTO`, default 5 hours - older records are dropped; `ZO_INGEST_ALLOWED_IN_FUTURE`, default 24 hours) and record shape limits (`ZO_COLS_PER_RECORD_LIMIT` 1000 in OSS, `ZO_INGEST_FLATTEN_LEVEL` 3).
- [ ] For log/trace correlation, map custom log field names in **Settings → Organization Parameters → Log Details** (Trace ID Field Name / Span ID Field Name); `trace_id`/`span_id` are the defaults.
- [ ] Keep dashboards and alert rules as JSON in git and apply them with a script - the UI is for exploring, the repo is the source of truth. Alert JSON exports omit the id and import always creates a new rule, so use `PUT /api/v2/{org}/alerts/{id}` (or the `o2` CLI / Terraform provider) for idempotent sync.
- [ ] If alerts must call a LAN/loopback webhook, remember OpenObserve's SSRF guard blocks private destinations by default: allow loopback with `ZO_SSRF_ALLOW_LOOPBACK=true` (homelab default) or private ranges with `ZO_SKIP_SSRF_CHECKS=true`.
- [ ] Give every dashboard a public link with frozen variable values when it is meant for a TV/wall-board or Glance board, and verify it renders without login. Public dashboards are beta: `ZO_PUBLIC_DASHBOARD_ENABLED` (default true), need `ZO_DISK_CACHE_ENABLED`, max 10 links per dashboard / 50 panels per link / 50 links per org, min refresh 60s, and only the configured "Default variable values" are used (viewers cannot change them). TV mode (`?kiosk=true&refresh=5m&theme=dark&fit=true`) requires login.
- [ ] Self-monitor the observability stack (`/healthz` and `/metrics`, `ZO_PROMETHEUS_ENABLED` default true) and never ingest its own logs back into itself - a feedback loop eats the disk.
- [ ] Keep dashboard queries cheap for long ranges: raise histogram intervals, avoid huge text fields in tables and set per-stream **Max Query Range** or `ZO_DEFAULT_MAX_QUERY_RANGE_DAYS`.
- [ ] Server-side **Sensitive Data Redaction is Enterprise/Cloud only** (not in Open Source) - redaction in the app and Collector is mandatory for OSS deployments.
- [ ] OpenObserve ships SLOs with burn-rate SLO alerts, Synthetics (HTTP/TCP/SSL/SSH/browser checks) and alert downtimes/dependencies - use them before building outside tools.
- [ ] Remember §3's sink rule: shipping is the default, the file is the fallback.

### A.2 OpenObserve RUM SDK (browser)

- [ ] Install `@openobserve/browser-rum` and `@openobserve/browser-logs`; initialize both once in the app entry point (never twice).
- [ ] Get the RUM client token from **Data → Data sources → Real User Monitoring**; inject it via env/build config.
- [ ] Pass the real context: `applicationId`, `clientToken`, `site` (host:port, no scheme/trailing slash), `organizationIdentifier`, `service`, `env` (`homelab` in the homelab), `version` (SemVer; add the git SHA and release datetime via `setGlobalContextProperty`), `apiVersion: "v1"`, and `insecureHTTP: true` only for LAN HTTP. `env` and `version` come from the build/runtime config (Vite env, generated manifest), never literals in the source.
- [ ] Enable `trackUserInteractions`, `trackResources` and `trackLongTasks` (SDK 0.4.4 defaults them to true; set them explicitly).
- [ ] Add explicit actions (`openobserveRum.addAction(name, context)`) with stable names from the `area:action` taxonomy; `addError(error, context)` or `openobserveLogs.logger.error(message, context)` for handled errors.
- [ ] Use `trackViewsManually: true` + `startView(name)` on SPA route changes, **or** rely on automatic tracking and `setViewName(name)` to rename the current view - calling `startView` on every route with automatic tracking creates duplicate views.
- [ ] `setUser({ id, ...tags })` with a pseudonymous id and non-sensitive tags only; `clearUser()` on logout; sessions are owned by the SDK (15 min inactivity timeout, readable at `openobserveRum.getInternalContext()?.session_id`).
- [ ] Set global context once (`setGlobalContext` / `setGlobalContextProperty`) and per-event context on actions; name custom events `area:action` with consistent context keys.
- [ ] Keep `forwardErrorsToLogs: true` on `openobserveLogs.init()` (not on `openobserveRum.init`) so uncaught browser errors reach OpenObserve's `_rumlog` stream; the backend log stream is different - correlate by `service`/`trace_id`/session id.
- [ ] Configure `allowedTracingUrls` (not `allowedTracingOrigins`) so RUM actions and API requests are one trace joined by `traceparent`; allow `traceparent, tracestate` (plus b3/datadog headers if used) in the backend's CORS `Access-Control-Allow-Headers`.
- [ ] Control consent and volume explicitly: `setTrackingConsent('granted' | 'not-granted')` (or the `trackingConsent` init option), `sessionSampleRate` (default 100), `sessionReplaySampleRate` (default 0), `telemetrySampleRate` (default 20), `excludedActivityUrls` and a `beforeSend` hook for scrubbing/dropping events.
- [ ] Gate replay deliberately: `startSessionReplayRecording()` / `stopSessionReplayRecording()` / `startSessionReplayRecording({ force: true })` on error paths; `defaultPrivacyLevel: 'mask-user-input' | 'mask'` (default `mask-user-input`) plus `data-o2-privacy="mask|hidden"` on sensitive elements (SDK >= 0.4.3). No replay without consent.
- [ ] Make the page CSP compatible: `connect-src` must include the OpenObserve `site`, and `worker-src blob:` is required for session replay.
- [ ] Know where data lands and where it is posted: RUM events in `_rumdata` (`source = 'browser'`), browser logs in `_rumlog`, replay in `_sessionreplay` - set retention/alerts on those streams. Cross-origin requests from the browser go to `${site}/rum/v1/{org}/rum`, `${site}/rum/v1/{org}/logs` and `${site}/rum/v1/{org}/replay` (e.g. `https://observe.example.com/rum/v1/default/rum`), or to a same-origin reverse proxy that forwards those paths.
- [ ] OpenObserve OSS allows CORS only for its `ZO_WEB_URL` by default (e.g. `http://localhost:5080`). A browser RUM frontend served from any other origin is blocked until you either add that origin (comma-separated) to `ZO_CORS_ALLOWED_ORIGINS` and restart OpenObserve, or reverse-proxy the `${site}/rum/v1/...` endpoints on the frontend's own origin.
- [ ] Pin the SDK version; use `@openobserve/browser-rum-slim` when you do not need session replay.
- [ ] Upload source maps from CI (`POST /api/{org}/sourcemaps`, tagged with the exact `service`/`env`/`version` of the SDK init) only where supported - it is an **Enterprise** feature (needs a token with `sourcemaps` RBAC); on OSS, say so and keep minified traces in mind.
- [ ] App RUM is enabled by the browser SDK init with the RUM client token - no server flag is needed. The server's `ZO_RUM_ENABLED` / `ZO_RUM_CLIENT_TOKEN` / `ZO_RUM_*` env vars only control RUM for the OpenObserve console's own UI.
- [ ] For Android/iOS/React Native apps, use the mobile RUM SDKs instead of the browser one: `@openobserve/mobile-react-native`, `ai.openobserve:o2-sdk-android-rum` or the iOS `OpenObserveRUM` package (all Beta; see the OpenObserve RUM mobile docs).

### A.3 Retention, memory & disk knobs

- [ ] Set retention per signal as per-stream config in the backend - e.g. logs 14 days, metrics 30 days, traces 7 days, RUM (`_rumdata`, `_rumlog`, `_sessionreplay`) 7 days. In OpenObserve: Streams → Stream Details → Data Retention (days) or `ZO_COMPACT_DATA_RETENTION_DAYS` (default 3650, min 3, `0` = forever, and per-type values like `30,logs:21,metrics:180` are accepted).
- [ ] Give the backend a memory budget and a disk cap: `ZO_MEMORY_BUDGET_PERCENT` (default 80, range 1-200; in the main source, not yet listed on the env-vars docs page), `ZO_COMPACT_FAST_MODE=false` (about half the memory), `ZO_MEMORY_CIRCUIT_BREAKER_ENABLED=false` / `ZO_MEMORY_CIRCUIT_BREAKER_RATIO=90`, `ZO_DISK_CACHE_MAX_SIZE` (default 50% of free disk).

### A.4 Send and validate one log record over OTLP/HTTP JSON

- [ ] Send one OTLP/HTTP JSON log record with Basic auth and the `stream-name` header; put the one-line JSON log in `body.stringValue` and `service.name` / `host.name` / `deployment.environment.name` in the resource attributes. Verified end-to-end against OpenObserve OSS - the line lands in `homelab_logs` with `process`, `level`, `message`, `request_id`, `host_name`, `service_name` and `deployment_environment_name` parsed:

```bash
# OPENOBSERVE_USER / OPENOBSERVE_PASSWORD come from the environment or a local .env
curl -sS -u "$OPENOBSERVE_USER:$OPENOBSERVE_PASSWORD" \
  -H 'Content-Type: application/json' \
  -H 'stream-name: homelab_logs' \
  -d "{\"resourceLogs\":[{\"resource\":{\"attributes\":[
    {\"key\":\"service.name\",\"value\":{\"stringValue\":\"myservice\"}},
    {\"key\":\"host.name\",\"value\":{\"stringValue\":\"myhost\"}},
    {\"key\":\"deployment.environment.name\",\"value\":{\"stringValue\":\"homelab\"}}]},
    \"scopeLogs\":[{\"logRecords\":[{
      \"timeUnixNano\":\"$(date +%s%N)\",\"severityText\":\"INFO\",
      \"body\":{\"stringValue\":\"{\\\"level\\\":\\\"info\\\",\\\"msg\\\":\\\"hello\\\",\\\"request_id\\\":\\\"r1\\\"}\"},
      \"attributes\":[{\"key\":\"process\",\"value\":{\"stringValue\":\"myservice\"}}]}]}]}]}" \
  http://observe.home.arpa/api/default/v1/logs
```

- [ ] Validate it with the OpenObserve SQL search API (`/api/{org}/_search?type=logs`, timestamps in microseconds, `size` caps hits) - replace the SQL, the `process` value and the time window:

```bash
S=$(( ($(date +%s) - 900) * 1000000 )); E=$(( $(date +%s) * 1000000 ))
curl -sS -u "$OPENOBSERVE_USER:$OPENOBSERVE_PASSWORD" \
  -H 'Content-Type: application/json' \
  -d "{\"query\":{\"sql\":\"SELECT * FROM \\\"homelab_logs\\\" WHERE process = 'myservice' ORDER BY _timestamp DESC\",\"start_time\":$S,\"end_time\":$E,\"from\":0,\"size\":3}}" \
  'http://observe.home.arpa/api/default/_search?type=logs' | jq -c '.hits[0]'
```

Expected (trimmed): `{"_timestamp":...,"body":"hello","deployment_environment_name":"homelab","host_name":"myhost","level":"info","process":"myservice","request_id":"r1","service_name":"myservice","severity":"INFO"}`. For RUM, query `"_rumdata"` instead of `"homelab_logs"` and filter on `service` instead of `process`.

---

## References

- OpenTelemetry semantic conventions, Logs Data Model, Collector configuration, sampling and context propagation: https://opentelemetry.io/docs/
- OpenTelemetry Collector batching deprecation: https://opentelemetry.io/blog/2026/collector-batching-migration/
- OTEP 4430 (span event API deprecation): https://github.com/open-telemetry/opentelemetry-specification/blob/main/oteps/4430-span-event-api-deprecation-plan.md
- Google SRE Book - Monitoring Distributed Systems & SLOs: https://sre.google/sre-book/monitoring-distributed-systems/ , https://sre.google/sre-book/service-level-objectives/
- Google SRE Workbook - Alerting on SLOs: https://sre.google/workbook/alerting-on-slos/
- Prometheus practices - naming, instrumentation, histograms, alerting: https://prometheus.io/docs/practices/
- Grafana dashboard best practices: https://grafana.com/docs/grafana/latest/dashboards/build-dashboards/best-practices/
- Brendan Gregg - The USE Method: https://www.brendangregg.com/usemethod.html
- OWASP Logging Cheat Sheet: https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html
- 12-Factor - Logs: https://12factor.net/logs
- PagerDuty Incident Response & Alerting Principles: https://response.pagerduty.com/
- web.dev - Web Vitals: https://web.dev/articles/vitals
- OpenObserve docs: https://openobserve.ai/docs/
