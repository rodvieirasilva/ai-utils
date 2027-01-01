# Observability Engineering Guide & Checklist

Technology-agnostic standards for making a service **explainable after the fact**: logs, metrics, traces, frontend RUM and product analytics, all wired so they correlate - with a ready integration path for OpenObserve.

> **How to use this guide**
> - **New project:** decide the three signals (and RUM for web/mobile) before the first deploy, so instrumentation is part of the scaffold, not a retrofit.
> - **Existing project:** audit signal by signal. For every unchecked item choose: fix now, open an issue, or accept the risk with a one-line reason.
> - Pair it with `backend-checklist.md` (services), `frontend-checklist.md` (web), `cli-checklist.md` (CLIs), `tui-checklist.md` (TUIs), `mobile-app-checklist.md` (apps), `desktop-app-checklist.md` (desktop) and `bash-checklist.md` (scheduled jobs).
> - This is the single observability checklist: the topic guides keep their own code-level rules, but logging/metrics/tracing/analytics policy lives here - link to it instead of restating it.

---

## 1. Signal Design & Naming

- [ ] Give every service a stable `service` name, an `env` (`production`, `staging`, `dev`) and a `version` (git SHA or SemVer), attached to every signal.
- [ ] Use OpenTelemetry semantic conventions for the common attributes (`service.name`, `deployment.environment`, `host.name`, `http.request.method`, `http.response.status_code`, `url.path`, `db.system`).
- [ ] Use one field vocabulary across logs, metrics and traces (`request_id`, `trace_id`, `span_id`, `user_id`, `route`) instead of per-signal synonyms - the MDC (§3) is where the request-scoped ones live.
- [ ] Timestamps in UTC (ISO-8601 or epoch), never local time.

## 2. Where the Signals Live by App Shape

| Shape | Primary evidence |
| :--- | :--- |
| Backend / API | request logs (`request_id`, `trace_id`) + RED metrics at `/metrics` + traces + `/healthz` `/readyz` |
| CLI (one-shot) | exit code + structured `stderr` logs + optional `--stats` summary; OTLP only for long-running commands |
| TUI | log file only (never the screen) + debug overlay (render time, queue depth); backend calls carry `request_id`/`trace_id` |
| Scheduled job / script | one structured summary line per run + counters emitted to the job dashboard |
| Web frontend | RUM (errors, web vitals, user interactions) + `traceparent` to the backend |
| Mobile app | mobile RUM / crash reports + the same backend correlation |

- [ ] Pick the row that matches the artifact and make sure its "primary evidence" exists before adding anything else.

## 3. Structured Logs

- [ ] Log one JSON object per event per line; never unstructured `printf` in new code.
- [ ] Make the output configurable: level (`--log-level` / `LOG_LEVEL`), format (`json` for machines, `text` for humans) and sink (stdout/stderr, file, or direct OTLP/HTTP to OpenObserve) - with sane defaults per environment.
- [ ] Support more than one sink when useful: a rotated file for offline debugging plus direct shipping to OpenObserve when it is reachable (file as the fallback buffer, not the only path).
- [ ] When shipping directly to OpenObserve, keep it non-blocking: bounded buffer, drop-or-spill policy on backpressure, and a warning when the exporter falls behind - a logging backend must never stall the app.

### Ambient Context (MDC)

- [ ] Keep one mapped diagnostic context per unit of work - `request_id`, `trace_id`, `span_id`, `session_id`, `user_id`, `route`, `host` - and build every log line from it instead of passing fields around by hand.
- [ ] Populate the MDC at the boundary (HTTP middleware, CLI run start, TUI session, job start), and propagate it to threads, async tasks, child processes (environment) and outbound calls (`traceparent`, `X-Request-Id`).
- [ ] Clear or reset the MDC when the unit of work ends, so context never leaks into the next request or task.
- [ ] Never put secrets, tokens or raw personal data in the MDC - it is copied into every line, error report and crash dump.
- [ ] Flatten the MDC into top-level JSON fields (not one nested blob) so search facets and dashboards can index each field.

- [ ] Every line has at least: `timestamp`, `level`, `service`, `env`, `message` - plus the MDC fields for request-scoped work.
- [ ] `message` is stable text ("payment failed"), context lives in fields (`order_id`, `amount`, `error`), so lines can be grouped and searched.
- [ ] Put an error's type, message and stack trace in fields of **one** entry; do not let a stack trace become dozens of separate lines.
- [ ] Redact centrally, never per call site: tokens, passwords, `Authorization` headers, cookies, private keys and personal-data payloads (see §9).
- [ ] Log at boundaries (request in/out, job start/end, outbound call, retry, decision), not on every internal line.
- [ ] Use levels honestly: `error` = someone must act, `warn` = degraded but handled, `info` = lifecycle, `debug` = off in production.
- [ ] Bound the file: rotation and retention, or a log shipper that owns it - an unbounded log file is a disk incident waiting to happen.
- [ ] Write a partial line only when you mean it: disable force-flush/short read timeouts that can cut a line in half.
- [ ] CLIs and TUIs: logs go to `stderr` or a log file - never into the data stream on `stdout`, and never onto a TUI screen (see `cli-checklist.md` and `tui-checklist.md`).

## 4. Traces

- [ ] Instrument with OTLP and one server span per request; child spans for outbound HTTP, database, queue and MCP calls.
- [ ] Propagate W3C `traceparent` from the edge (reverse proxy, load balancer) through every hop, including background jobs and message queues.
- [ ] Set span status on failure and attach the exception as a span event; never drop the error context between log and span.
- [ ] Correlate logs and traces by `trace_id`/`span_id` in both directions (log → trace, trace → logs); the MDC is the single source of those ids.
- [ ] Choose sampling deliberately (head sampling per service, or tail sampling in the collector) and document it.

## 5. Metrics

- [ ] Expose Prometheus text at `/metrics` (counters, gauges, histograms with meaningful buckets), or `statlite-metrics/v1` JSON for very small apps - see the StatLite note in `backend-checklist.md`.
- [ ] Instrument the RED signals per route: requests, errors, duration (histogram), plus in-flight requests.
- [ ] Export runtime/process metrics (CPU, RSS, heap, GC, open FDs, goroutines/threads) for free from the runtime you use.
- [ ] Instrument business events too: jobs succeeded/failed, messages sent, queue depth - not only HTTP.
- [ ] Keep label sets bounded and documented; never label a metric with user ids, request ids, file paths or raw URLs.
- [ ] Metric names are an API: stable, prefixed by service (`myservice_http_requests_total`), documented in the README.
- [ ] Expose a `/healthz` (liveness) and `/readyz` (readiness) - uptime checks and process supervisors depend on them.
- [ ] For short-lived commands do not fake a `/metrics` endpoint: the exit code is the metric, and an optional `--stats` summary or OTLP export covers durations, counts and retries.
- [ ] For TUIs, treat the debug overlay (render time, queue depth, memory) as the metrics dashboard and log the same fields to the log file.

## 6. Frontend RUM & Product Analytics (OpenObserve RUM)

For web frontends, use OpenObserve's own RUM instead of bolting on a separate analytics product.

- [ ] Install `@openobserve/browser-rum` and `@openobserve/browser-logs`; initialize both once in the app entry point.
- [ ] Get the RUM client token from **Data → Data sources → Real User Monitoring** in OpenObserve; inject it via env/build config, never hardcode or commit it.
- [ ] Pass the real context: `applicationId`, `clientToken`, `site` (host:port), `organizationIdentifier`, `service`, `env`, `version`, `apiVersion: "v1"`, and `insecureHTTP: true` only for LAN HTTP.
- [ ] Enable `trackUserInteractions` (clicks and form submissions), `trackResources` and `trackLongTasks` - that is what answers "which button do users press".
- [ ] Add explicit actions for the buttons that matter (`openobserveRum.addAction(name, context)`) with stable names (`click:refresh-dashboard`), and `addError` for handled errors that never reach the console.
- [ ] Call `startView` on SPA route changes so views match pages, not the first load.
- [ ] Identify the user with a pseudonymous id plus non-sensitive tags (`setUser({ id, role, plan, device_kind })`); never e-mail, name or document ids. `clearUser` on logout.
- [ ] Let the SDK own the session id, mark login/logout so sessions mean something, and carry the session id on any event you send yourself.
- [ ] Set global context once (`setGlobalContextProperty`: app version, site, device kind) and per-event context on actions (`addAction("dashboard:refresh", { panel, range })`).
- [ ] Name custom events with a stable taxonomy - `area:action` (`tv:play`, `dashboard:refresh`) - and always send the same context keys for the same event.
- [ ] Attach the current view and feature-flag values (`addFeatureFlagEvaluation`) to events so the analytics can be sliced later.
- [ ] Set `defaultPrivacyLevel` to `mask-user-input` (or `mask`) for family/homelab users and never record replay without consent (policy in §9).
- [ ] Keep `forwardErrorsToLogs: true` so frontend errors land in the same log stream as backend ones.
- [ ] Watch Core Web Vitals (LCP, FID/INP, CLS) from the RUM dashboard; treat them as regression signals, not vanity numbers.
- [ ] For Android/iOS/React Native apps, use the mobile RUM SDKs instead of the browser one (see the OpenObserve RUM docs).

## 7. Error Traceability & Alerting

- [ ] Every error is traceable: which service/route, what failed, for which request (`request_id`, `trace_id`), affecting how many users.
- [ ] Group identical errors (type + top stack frame + route) so one issue is one row, not 500 events.
- [ ] Alert on new issues and on error-rate spikes - not on every occurrence.
- [ ] Every alert has a threshold, a cooldown/`for` window, a runbook line, and a recovery notification.
- [ ] Route alerts to a channel a human reads (the homelab WhatsApp gateway, e-mail) and test both firing and recovery.
- [ ] Dashboards link error → trace → log for the same request; if a person has to copy an id between three screens, automate one of the steps.

## 8. OpenObserve Integration (ready wiring)

- [ ] Prefer OTLP for new projects - OpenObserve's own recommendation: OTLP/HTTP (4318) is the simple default, OTLP/gRPC (4317 locally, 5081 on OpenObserve) when HTTP/2 is available.
- [ ] Send OTLP over HTTP to the collector relay (e.g. `http://127.0.0.1:4318/v1/logs`, `/v1/metrics`, `/v1/traces`) or directly to `POST /api/{org}/v1/logs|v1/metrics|v1/traces`.
- [ ] For non-OTLP shippers, JSON is the portable log format (`POST /api/{org}/{stream}/_json`, one object per line) and HEC covers Splunk-style forwarders (`POST /api/{org}/_hec`).
- [ ] File logs are not an alternative to shipping: keep the file for offline debugging and tail it with a collector (filelog), or export straight from the app - choose per deployment and make it a config knob, not a hardcoded path.
- [ ] Send Prometheus metrics by remote write to `POST /api/{org}/prometheus/api/v1/write` (vmagent or any remote-write client).
- [ ] Authenticate with basic auth (user/password, `Authorization: Basic base64(user:password)`) or an ingestion token; keep credentials in the environment or a root-only file, never in the repo.
- [ ] Use `org = default` for the homelab and name streams predictably (`<service>_logs`, `<service>_metrics`), so dashboards and retention policies can be automated.
- [ ] Enable RUM on the server (`ZO_RUM_ENABLED=true`, `ZO_RUM_CLIENT_TOKEN=...`) only for apps you actually instrument.
- [ ] Keep dashboards and alert rules as JSON in git and apply them with a script - the UI is for exploring, the repo is the source of truth.
- [ ] Give every dashboard a public link with frozen variable values when it is meant for a TV/Glance board, and verify it renders without login.
- [ ] Self-monitor the observability stack (health, disk, memory) and never ingest its own logs back into itself - a feedback loop eats the disk.

## 9. Privacy, Retention & Cost

- [ ] Classify what you collect: operational telemetry vs. user behavior; collect the minimum that answers a real question.
- [ ] No personal data in logs or analytics: no e-mails, phone numbers, addresses, chat contents, or raw input text.
- [ ] Pseudonymize users (`user_id` random, not e-mail/CPF) and document the mapping outside the telemetry.
- [ ] Mask form inputs and any personal content before session replay; respect consent and give an off switch.
- [ ] Set retention per signal (logs days, metrics weeks, traces days, RUM sessions days) as per-stream config in the backend, plus a memory budget for that backend - a homelab node is not a cloud data lake.
- [ ] Sample high-volume signals (RUM sessions, spans) instead of deleting whole categories.
- [ ] Watch the disk: a log aggregator with default settings will happily fill a phone.

## 10. Before Shipping

- [ ] Smoke test the loop end to end: one request produces one log line, one metric increment and one trace, all sharing the same `trace_id`.
- [ ] Open the dashboards as a user would (public link, TV, phone browser) and confirm they are not empty.
- [ ] Fire one alert on purpose and confirm the notification and the recovery arrive.
- [ ] Check the error path: an uncaught exception is visible with its stack trace and request context.
- [ ] Re-read the collected fields and ask of each one: would this person be embarrassed to see it public?
