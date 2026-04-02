# Robust logging/tracking and error framework blueprint

## Current implementation note (2026-04)

This blueprint contains aspirational guidance plus production-target architecture. The repository now also has live implementation pieces:
- generated telemetry catalog contracts (schema + codegen + parity checks),
- configurable client telemetry delivery knobs + queue snapshot diagnostics,
- server ingestion pipeline stages for validation/enrichment/persistence/attempt recording,
- bootstrap fail-fast observability guardrails for non-dev/test environments.

Use this document for architecture direction, and treat `docs/telemetry-scalability-extendability-audit.md` as the execution-status tracker.

## Why this exists

The repository already reserves client and server namespaces for logging/tracking and errors, but those files are still mostly scaffolding. This document answers the next architectural question directly:

- what belongs on the **client**,
- what belongs on the **server**,
- and what **database tables** a serious social media platform needs so the framework is not weak or minimal.

This is written for a production-grade social app with feed ranking, messaging, realtime updates, moderation, payments/commerce, signup funnels, search, and background jobs.

---

## 1. Guiding rule: observability and errors are full-stack systems

For a real social media app:

- the **client** owns capture of app-local behavior, UX state, device/network context, and pre-ingestion buffering;
- the **server** owns canonical ingestion, enrichment, aggregation, correlation, routing, alerting, retention, privacy enforcement, and incident response;
- the **database/storage layer** must support both raw-event retention and query-friendly derived tables.

So neither logging/tracking nor error handling should live only on one side.
They are platform capabilities that span:

1. client runtime,
2. API layer,
3. background jobs,
4. data pipeline,
5. analytics/audit/incident tooling.

---

## 1B. Completeness rules pulled from the project guidance corpus

After reviewing the `ChatGPTDataSources` material, the observability/error framework needs a few explicit completeness rules so it matches the rest of the app philosophy:

1. **Treat every feature as a distributed system.**
   Network loss, retries, stale cache, local persistence, and server truth reconciliation are first-class concerns, not edge cases.
2. **Instrument state transitions, not just failures.**
   Every feature should emit transitions such as `idle -> loading -> loaded`, `loading -> offline`, `syncing -> failed`, `failed -> retrying`, or `pendingUpload -> uploaded`.
3. **Cover full vertical slices, not isolated screens.**
   Logging/error handling must describe the full pipeline for a feature: UI action -> local state mutation -> network request -> backend processing -> async follow-up jobs -> final user-visible state.
4. **Make sanitization observable.**
   Since the broader repo guidance emphasizes input sanitization at every boundary, the framework should log sanitization outcomes, validation rejects, and policy blocks without leaking raw secrets/PII.
5. **Support offline continuity.**
   A serious implementation must observe queue depth, retry age, local draft state, replay attempts, conflict outcomes, and idempotency behavior.
6. **Correlate client and server truth.**
   Every important flow should be joinable through request ids, trace ids, session ids, device ids, idempotency keys, and draft/job identifiers.

Those rules change the framework from “good logging” into a platform-grade reliability system for a social app.

## 1C. Feature-pipeline coverage required for completeness

A complete framework for this app cannot stop at generic app logs. It must explicitly support the major feature pipelines suggested by the repo structure and planning docs:

- **Authentication pipeline**: login, signup, verification, session refresh, logout, lockout, fraud checks.
- **Feed pipeline**: feed request, ranking version, pagination, hydration, impression tracking, creator/post actions.
- **Explore/search pipeline**: query submission, ranking source, filters, result impressions, clickthrough, no-result diagnostics.
- **Messaging pipeline**: thread open, websocket connect/disconnect, send enqueue, delivery, read receipt, retry queue, moderation block.
- **Groups pipeline**: membership changes, task updates, group feed actions, admin actions, invitation flows.
- **Commerce pipeline**: store view, item exposure, purchase attempt, payment result, refund/dispute, purchase-to-DM handoff.
- **Moodboard/media pipeline**: draft creation, asset import, transform/edit operations, upload/processing, export/post handoff.
- **Notifications pipeline**: notification produced, fanout scheduled, delivery attempted, opened, deep-link routed, dismiss/mark-read.
- **Profiles/social graph pipeline**: profile load, follow/request state changes, block/report actions, tab impressions.
- **Recommendation/search-indexing platform pipelines**: candidate generation, ranking, freshness lag, invalidation, experiment assignment.
- **Moderation/safety pipeline**: report intake, automatic classifier signals, review queue placement, enforcement action, appeal outcome.
- **Background-job pipeline**: enqueue, dequeue, attempt count, failure class, retry schedule, dead-letter handling.

If any of those pipelines are invisible in telemetry or unclassifiable in the error framework, the implementation is not complete enough for the product you are building.

## 1D. Required local client persistence tables / stores

The earlier table section focused on canonical server storage, but completeness for this app also requires client-local persistence for unstable network conditions. The iOS app should eventually have local stores equivalent to:

- `telemetry_outbox`
  - queued analytics/diagnostic/error payloads waiting for upload
  - columns/fields: `id`, `event_type`, `priority`, `enqueued_at`, `next_retry_at`, `attempt_count`, `payload_json`, `privacy_class`
- `breadcrumb_ring_buffer`
  - rolling local context before crash/error flush
  - fields: `sequence`, `occurred_at`, `screen`, `action`, `request_id`, `trace_id`, `metadata_json`
- `feature_state_snapshot`
  - last-known state machine snapshot for fragile flows like signup, media upload, composer drafts, purchases
  - fields: `feature_key`, `entity_id`, `state_name`, `captured_at`, `snapshot_json`
- `retry_operation_queue`
  - canonical local queue for idempotent retries
  - fields: `id`, `operation_type`, `entity_id`, `idempotency_key`, `status`, `attempt_count`, `next_retry_at`, `request_json`
- `crash_staging_report`
  - persisted unsent crash/error reports after relaunch
  - fields: `id`, `captured_at`, `fingerprint`, `context_json`, `stacktrace_sanitized`

These do not replace server truth; they are what let the client survive partial failure long enough to report and recover correctly.

## 2. Logging / tracking framework: what lives on the client

The client logging/tracking framework should not try to be the source of truth for the whole platform. Its job is to capture what only the device can know and to ship that data safely and reliably.

### Client logging responsibilities

The client should own these responsibilities:

#### A. App runtime logs

Structured logs emitted by the app itself:

- screen lifecycle logs,
- navigation transitions,
- auth flow transitions,
- realtime connection state changes,
- local cache/offline queue events,
- media upload/download lifecycle,
- user action logs for high-value flows,
- feature flag exposure logs,
- local performance warnings.

These logs should be structured, not plain text only.
Every client log event should include:

- `event_id`,
- `occurred_at`,
- `session_id`,
- `user_id` if authenticated,
- `anonymous_id` if not authenticated,
- `device_id`,
- `platform` / app version / build number,
- `network_type`,
- `screen_name`,
- `route_name`,
- `feature_area`,
- `severity`,
- `privacy_class`,
- redacted metadata payload.

#### B. Product analytics and funnel tracking

The client is the best place to record:

- impression events,
- clicks/taps,
- dwell time starts/stops,
- composer opens/abandons,
- signup funnel step completion,
- search queries submitted,
- notification opens,
- CTA conversion attempts,
- recommendation exposure events,
- experiment bucket exposure.

Important rule: the client captures the event, but the server remains the canonical place where it is validated, enriched, deduplicated, and joined with other data.

#### C. Client diagnostics

The client should capture diagnostics that the server can never infer directly, such as:

- app foreground/background transitions,
- memory pressure warnings,
- render hitch / dropped frame signals,
- local persistence failures,
- websocket disconnect reason as seen on device,
- reachability changes,
- OS-level push permission state,
- battery / thermal state if relevant,
- local queue backlog size,
- current feature flag snapshot.

#### D. Client-side sampling, buffering, and redaction

The client should own:

- event buffering for flaky/offline conditions,
- priority queues for critical vs non-critical telemetry,
- local rate limiting,
- privacy filtering before transmission,
- payload redaction of PII/secrets,
- event size limits,
- backoff / retry policy,
- flush scheduling,
- debug-mode local console formatting.

#### E. Error capture at the edge

The client should capture:

- handled errors that affect UX,
- unhandled crashes if crash reporting is integrated,
- recoverable transport failures,
- validation failures worth instrumenting,
- unexpected state machine transitions,
- rendering/performance anomalies,
- media pipeline failures,
- local database/keychain failures.

### F. State-machine observability

Because the planning docs repeatedly emphasize deterministic state continuity, each feature should define explicit observable state transitions.

Examples that should be first-class telemetry and error context:

- `signup.identifier.entered -> signup.verification.pending -> signup.verification.verified`
- `postComposer.draftSaved -> media.pendingUpload -> media.retryQueued -> media.uploaded`
- `messaging.socket.connected -> messaging.send.pending -> messaging.send.delivered`
- `purchase.pending -> purchase.processorAwaiting -> purchase.completed`
- `feed.loading -> feed.loaded` or `feed.loading -> feed.offline_stale`

This matters because many serious bugs are not single exceptions; they are invalid or stuck transitions.

### G. Sanitization and validation telemetry

The client should emit privacy-safe events for:

- input normalization applied,
- validation rejected before request send,
- local policy block (rate limit, unsupported media, invalid state),
- payload trimmed/redacted before telemetry upload,
- replay prevented because an idempotency key already exists.

Those events should record rule identifiers and outcome categories, not raw secret values.

### What should **not** live only on the client

The client should **not** be the only place for:

- canonical audit trails,
- final moderation decisions,
- cross-user analytics truth,
- abuse scoring,
- payments/compliance logs,
- durable incident timelines,
- global SLO/SLA measurements,
- deduplicated crash/error fingerprints across the whole product.

---

## 3. Logging / tracking framework: what lives on the server

The server side is where logging/tracking becomes a platform, not just telemetry emission.

### Server logging/tracking responsibilities

#### A. Request / response observability

The server must log and correlate:

- request start/end,
- request id / trace id / span id,
- actor identity,
- auth context,
- route/controller/service/worker identifiers,
- response status,
- latency breakdown,
- downstream dependency timings,
- rate-limit decisions,
- cache hits/misses,
- DB query counts / slow query markers,
- websocket session lifecycle,
- queue job lifecycle.

#### B. Canonical analytics ingestion

The server should own the ingestion API and validation pipeline for:

- client analytics events,
- server-generated analytics events,
- worker-generated analytics events,
- abuse signals,
- recommendation/search diagnostics,
- A/B test exposure and outcome events.

That means the server should:

- authenticate or bind the event source,
- stamp canonical receive time,
- validate schema version,
- enrich with geo/device/account context,
- deduplicate repeated client retries,
- reject unsafe payloads,
- redact sensitive fields,
- route raw events into durable storage.

#### C. Audit and compliance logging

This must live on the server.
Examples:

- account creation,
- login success/failure,
- verification sent/verified,
- password reset,
- email/phone changes,
- settings/privacy changes,
- moderation actions,
- role/permission changes,
- payout/commerce actions,
- refund/dispute actions,
- admin/staff access,
- content takedowns,
- suspicious session revocations.

Audit logs must be append-only and tamper-evident in practice.

#### D. Incident diagnostics and SRE telemetry

The server must own:

- aggregated service health,
- background worker failure rates,
- queue depth monitoring,
- search indexing lag,
- realtime fanout lag,
- notification delivery lag,
- DB contention indicators,
- cache saturation,
- third-party dependency health,
- alert rule evaluation inputs.

#### E. Privacy enforcement and retention

The server is the only safe place to enforce:

- retention windows,
- field-level encryption / hashing,
- tenant/account deletion policies,
- legal hold rules,
- region-aware storage rules,
- export/delete workflows,
- PII minimization policy.

### F. Server-side pipeline ownership by feature

To be complete, the server observability platform should expose dedicated ownership for:

- auth/security telemetry and audit events,
- feed/ranking telemetry and experiment joins,
- realtime delivery diagnostics,
- queue/worker execution traces,
- moderation and abuse signal events,
- commerce/payment/dispute audit trails,
- notification fanout and delivery metrics,
- media processing and derivative-generation diagnostics.

In other words, the server platform should provide the common ingestion/fingerprinting/storage machinery, while each product pipeline registers its own canonical event families, error codes, and alert thresholds.

---

## 4. Robust logging/tracking pipeline design

A robust framework should have this end-to-end shape:

1. **Client capture layer**
   - app logger,
   - analytics emitter,
   - diagnostics collector,
   - local buffer,
   - privacy redactor,
   - retry scheduler.
2. **Ingress layer**
   - `/telemetry/events`, `/telemetry/errors`, `/telemetry/performance`, `/audit/internal` style endpoints,
   - auth / source validation,
   - schema validation,
   - dedupe checks.
3. **Processing layer**
   - event enrichment,
   - normalization,
   - redaction,
   - fingerprinting,
   - fanout to storage destinations.
4. **Hot storage**
   - recent searchable events,
   - incident dashboards,
   - trace lookups,
   - support tooling.
5. **Cold / warehouse storage**
   - long-horizon analytics,
   - ML / ranking analysis,
   - product funnel analysis,
   - compliance archives.
6. **Derived aggregates**
   - daily cohorts,
   - per-route latency summaries,
   - crash-free session metrics,
   - feature adoption trends,
   - moderation and abuse dashboards.
7. **Alerting / ops tooling**
   - pager triggers,
   - threshold alerts,
   - anomaly detection,
   - incident timelines.

---

## 5. Database tables for a robust logging / tracking framework

A real implementation should not collapse everything into one generic `logs` table. You need a set of raw, normalized, and derived tables.

## 5A. Core event tables

### `telemetry_event_stream`

Canonical append-only raw event table for client and server telemetry.

Suggested columns:

- `id` (uuid, pk)
- `event_name`
- `event_family` (`analytics`, `diagnostic`, `performance`, `abuse_signal`, `business_event`)
- `source_runtime` (`ios`, `server_api`, `worker`, `admin_console`)
- `source_component`
- `schema_version`
- `occurred_at_client`
- `received_at_server`
- `processed_at`
- `user_id` nullable
- `anonymous_id` nullable
- `session_id` nullable
- `device_id` nullable
- `request_id` nullable
- `trace_id` nullable
- `span_id` nullable
- `feature_area`
- `screen_or_route`
- `privacy_class`
- `sampling_rate`
- `dedupe_key`
- `payload_json`
- `redacted_payload_json`
- `ingestion_status`
- `drop_reason` nullable

Indexes:

- `(event_name, received_at_server desc)`
- `(user_id, received_at_server desc)`
- `(session_id, received_at_server desc)`
- `(request_id)`
- `(trace_id)`
- `(feature_area, received_at_server desc)`

### `telemetry_ingestion_attempt`

Tracks all ingestion tries, retries, parsing failures, and validation failures.

Columns:

- `id`
- `event_id` nullable
- `source_runtime`
- `received_at`
- `http_status`
- `validation_result`
- `error_code` nullable
- `retryable`
- `payload_size_bytes`
- `ip_hash`
- `user_agent_hash`

### `telemetry_schema_registry`

Tracks event schema definitions and active versions.

Columns:

- `id`
- `event_name`
- `version`
- `owner_team`
- `json_schema`
- `status`
- `created_at`
- `deprecated_at` nullable

## 5B. Analytics-specific tables

### `analytics_event_fact`

Normalized analytics fact table for reporting and product analysis.

Columns:

- `id`
- `event_id`
- `event_date`
- `event_name`
- `user_id` nullable
- `anonymous_id` nullable
- `session_id` nullable
- `experiment_assignment_id` nullable
- `feature_area`
- `surface`
- `country_code` nullable
- `app_version` nullable
- `os_version` nullable
- `device_class` nullable
- `value_numeric` nullable
- `value_text` nullable
- `properties_json`

### `analytics_session_fact`

Session-level summary table.

Columns:

- `id`
- `session_id`
- `user_id` nullable
- `anonymous_id`
- `started_at`
- `ended_at`
- `duration_ms`
- `app_version`
- `platform`
- `network_profile`
- `crashed`
- `foreground_count`
- `screen_view_count`
- `error_count`
- `critical_error_count`

### `analytics_funnel_step_fact`

Needed for signup/login/checkout/post-compose funnels.

Columns:

- `id`
- `funnel_name`
- `funnel_run_id`
- `user_id` nullable
- `anonymous_id` nullable
- `session_id`
- `step_name`
- `step_order`
- `entered_at`
- `completed_at` nullable
- `abandoned_at` nullable
- `exit_reason` nullable
- `experiment_assignment_id` nullable

### `analytics_experiment_assignment`

Columns:

- `id`
- `experiment_key`
- `variant_key`
- `user_id` nullable
- `anonymous_id` nullable
- `assigned_at`
- `assignment_context_json`

## 5C. Diagnostics / performance tables

### `performance_metric_stream`

For latency and device/app performance events.

Columns:

- `id`
- `metric_name`
- `source_runtime`
- `occurred_at`
- `user_id` nullable
- `session_id` nullable
- `request_id` nullable
- `trace_id` nullable
- `metric_value`
- `metric_unit`
- `feature_area`
- `dimensions_json`

### `request_trace`

Top-level request trace summary for APIs.

Columns:

- `id`
- `request_id`
- `trace_id`
- `route_name`
- `method`
- `user_id` nullable
- `status_code`
- `started_at`
- `ended_at`
- `duration_ms`
- `db_duration_ms`
- `cache_duration_ms`
- `external_io_duration_ms`
- `rate_limited`
- `error_fingerprint` nullable

### `request_span`

Detailed spans under a trace.

Columns:

- `id`
- `trace_id`
- `span_id`
- `parent_span_id` nullable
- `span_type` (`controller`, `service`, `db`, `cache`, `external_http`, `queue_publish`, `search`)
- `name`
- `started_at`
- `ended_at`
- `duration_ms`
- `status`
- `metadata_json`

### `client_diagnostic_snapshot`

Periodic or event-triggered state snapshots from devices.

Columns:

- `id`
- `user_id` nullable
- `session_id` nullable
- `device_id`
- `captured_at`
- `app_version`
- `build_number`
- `os_version`
- `network_type`
- `battery_state` nullable
- `thermal_state` nullable
- `memory_warning_count`
- `offline_queue_depth`
- `feature_flags_json`
- `snapshot_json`

## 5D. Audit / abuse / security tables

### `audit_log`

Append-only audit table for compliance and sensitive state changes.

Columns:

- `id`
- `occurred_at`
- `actor_type` (`user`, `admin`, `system`, `worker`)
- `actor_user_id` nullable
- `actor_admin_id` nullable
- `target_type`
- `target_id`
- `action_name`
- `request_id` nullable
- `trace_id` nullable
- `ip_hash` nullable
- `user_agent_hash` nullable
- `result` (`success`, `failure`, `denied`)
- `reason_code` nullable
- `before_json` nullable
- `after_json` nullable
- `metadata_json`

### `abuse_signal_event`

Columns:

- `id`
- `occurred_at`
- `signal_type`
- `user_id` nullable
- `session_id` nullable
- `device_id` nullable
- `request_id` nullable
- `risk_score`
- `signal_payload_json`
- `action_taken` nullable

### `security_incident`

Columns:

- `id`
- `created_at`
- `incident_type`
- `severity`
- `status`
- `primary_user_id` nullable
- `linked_audit_log_id` nullable
- `linked_error_fingerprint` nullable
- `summary`
- `details_json`
- `resolved_at` nullable

## 5E. Derived operational summary tables

### `service_health_rollup_hourly`

Columns:

- `id`
- `hour_bucket`
- `service_name`
- `route_group` nullable
- `request_count`
- `error_count`
- `p50_latency_ms`
- `p95_latency_ms`
- `p99_latency_ms`
- `rate_limit_count`
- `timeout_count`

### `client_release_health_daily`

Columns:

- `id`
- `day_bucket`
- `platform`
- `app_version`
- `sessions`
- `crash_free_sessions_pct`
- `users_affected_by_errors`
- `critical_error_rate`
- `median_startup_ms`
- `median_feed_load_ms`

---

## 6. Error framework: what lives on the client

The client error framework should do more than throw generic messages or print debug strings.
It should be a typed system for user experience, diagnostics, retryability, and telemetry.

### Client error framework responsibilities

#### A. Typed error taxonomy

The client should classify errors into stable categories such as:

- `network.unreachable`
- `network.timeout`
- `network.badResponse`
- `auth.invalidCredentials`
- `auth.verificationRequired`
- `auth.sessionExpired`
- `permissions.denied`
- `validation.invalidField`
- `storage.keychainFailure`
- `storage.databaseFailure`
- `media.uploadFailed`
- `realtime.connectionLost`
- `feature.invariantViolation`
- `unknown.unexpected`

Each error should carry:

- user-facing message policy,
- developer/debug message,
- severity,
- retryability,
- expected-vs-unexpected flag,
- analytics/error reporting policy,
- remediation action (`retry`, `reauth`, `contact_support`, `ignore`, `fallback`).

#### B. UX presentation policy

The client should decide whether an error becomes:

- inline field validation,
- toast/banner,
- blocking modal,
- full-screen failure state,
- silent logging only,
- automatic retry without user interruption.

#### C. Error context capture

Before sending an error report, the client should attach:

- current screen,
- flow state,
- feature flags,
- network status,
- request id if any,
- session id,
- local queue state,
- build/app version,
- correlation ids from the backend.

#### D. Offline-aware recovery

The client error framework should integrate with:

- offline queue replay,
- retry scheduling,
- exponential backoff,
- idempotency protection,
- stale-cache fallback,
- session refresh coordination.

#### E. Crash and fatal-state reporting

For fatal issues, the client should support:

- crash capture,
- last-breadcrumb buffer,
- last-screen buffer,
- last-network-call buffer,
- release-health reporting,
- crash grouping fingerprint.

---

## 7. Error framework: what lives on the server

The server error framework is where platform reliability becomes actionable.

### Server error framework responsibilities

#### A. Canonical API error model

The server should produce a consistent error envelope with fields like:

- `error_code`
- `error_category`
- `message`
- `user_message` nullable
- `request_id`
- `trace_id`
- `retryable`
- `retry_after_ms` nullable
- `field_errors` nullable
- `details` nullable for trusted internal consumers only

#### B. Server-side classification and mapping

The server should classify internal failures into stable categories:

- validation
- auth
- permissions
- not_found
- conflict
- rate_limited
- dependency_failure
- timeout
- invariant_violation
- moderation_block
- payment_failure
- infrastructure_failure
- unknown

#### C. Fingerprinting and deduplication

Every server error event should be fingerprinted using:

- normalized error type,
- route/service/worker name,
- normalized stack or failure origin,
- dependency target,
- major context dimensions.

This enables grouping and alerting instead of noisy one-off records.

#### D. Incident and remediation workflow

The server side should connect errors to:

- alert rules,
- on-call severity,
- issue creation,
- incident timelines,
- affected user counts,
- rollback / feature-flag mitigation.

#### E. Error-budget / SLO integration

Robust server error handling must feed:

- API availability SLO,
- latency SLO,
- background worker success SLO,
- notification delivery SLO,
- search freshness SLO,
- realtime connection success SLO.

### F. Error framework completeness checklist

A complete error platform for this app must cover more than thrown exceptions. It must also capture:

- failed state transitions,
- retry exhaustion,
- dead-lettered operations,
- partial-success flows (for example upload succeeded but post publish failed),
- moderation/policy denials,
- dependency degradation (email, SMS, payment, push, search, storage),
- data consistency conflicts between local and remote truth,
- release-specific regressions,
- high-volume “soft failures” that harm UX without crashing.

If those are missing, the system will look healthy on paper while users still experience broken flows.

---

## 8. Database tables for a robust error framework

## 8A. Raw error event tables

### `error_event`

Canonical error record for both client-reported and server-generated errors.

Columns:

- `id`
- `source_runtime` (`ios`, `server_api`, `worker`, `admin_console`)
- `error_family` (`handled`, `unhandled`, `crash`, `warning`, `validation`, `dependency`)
- `error_code`
- `error_category`
- `fingerprint`
- `severity`
- `occurred_at`
- `received_at`
- `user_id` nullable
- `session_id` nullable
- `device_id` nullable
- `request_id` nullable
- `trace_id` nullable
- `span_id` nullable
- `route_or_screen`
- `feature_area`
- `retryable`
- `user_visible`
- `app_version` nullable
- `build_number` nullable
- `os_version` nullable
- `server_release` nullable
- `message_sanitized`
- `debug_message_sanitized` nullable
- `metadata_json`

Indexes:

- `(fingerprint, occurred_at desc)`
- `(error_code, occurred_at desc)`
- `(user_id, occurred_at desc)`
- `(request_id)`
- `(trace_id)`
- `(severity, occurred_at desc)`

### `error_occurrence_context`

Extended context payload split from the hot error record.

Columns:

- `id`
- `error_event_id`
- `breadcrumb_json`
- `request_context_json`
- `device_context_json`
- `feature_flag_context_json`
- `stacktrace_sanitized` nullable
- `local_state_snapshot_json` nullable

## 8B. Grouping and triage tables

### `error_fingerprint`

One row per grouped issue.

Columns:

- `id`
- `fingerprint`
- `first_seen_at`
- `last_seen_at`
- `current_status` (`open`, `acknowledged`, `monitoring`, `resolved`, `ignored`)
- `severity`
- `title`
- `owning_team`
- `runbook_url` nullable
- `latest_error_code`
- `latest_message_sanitized`
- `regression_count`

### `error_fingerprint_impact_daily`

Columns:

- `id`
- `fingerprint_id`
- `day_bucket`
- `occurrence_count`
- `affected_users`
- `affected_sessions`
- `affected_requests`
- `crash_count`
- `critical_count`

### `error_alert_rule`

Columns:

- `id`
- `rule_name`
- `source_runtime`
- `match_expression_json`
- `threshold_count`
- `threshold_window_minutes`
- `severity`
- `destination`
- `enabled`

### `error_alert_trigger`

Columns:

- `id`
- `alert_rule_id`
- `fingerprint_id` nullable
- `triggered_at`
- `trigger_window_start`
- `trigger_window_end`
- `observed_count`
- `status`
- `acknowledged_by` nullable

## 8C. Crash / release health tables

### `client_crash_report`

Columns:

- `id`
- `error_event_id`
- `crash_type`
- `signal_name` nullable
- `thread_name` nullable
- `stacktrace_sanitized`
- `binary_images_json` nullable
- `last_breadcrumb_at`
- `app_uptime_ms` nullable

### `release_error_budget_daily`

Columns:

- `id`
- `day_bucket`
- `runtime`
- `release_version`
- `requests_or_sessions`
- `error_events`
- `critical_error_events`
- `budget_target`
- `budget_consumed`
- `budget_remaining`

## 8D. Support / remediation tables

### `user_error_case`

Useful for support and trust teams when a user is repeatedly blocked by the same issue.

Columns:

- `id`
- `user_id`
- `primary_fingerprint_id`
- `opened_at`
- `last_seen_at`
- `status`
- `support_ticket_id` nullable
- `summary`
- `resolution_notes` nullable

### `incident_timeline_event`

Columns:

- `id`
- `incident_id`
- `event_at`
- `event_type`
- `actor`
- `details_json`

---

## 9. Recommended ownership split in this repository

### Client-side (`ios-app/Muses3/PlatformCore/LoggingTracking` and `ios-app/Muses3/PlatformCore/Errors`)

These folders should own:

- log/event/error models,
- client-side redaction,
- buffering/flush policies,
- diagnostics collectors,
- local breadcrumb capture,
- UX presentation policy for errors,
- client correlation context,
- local debug tooling.

They should **not** own canonical backend analytics truth, compliance audit history, or long-term incident storage.

### Server-side (`server/Sources/MusesServer/Core/LoggingTracking` and `server/Sources/MusesServer/Core/Errors`)

These folders should own:

- ingestion and normalization,
- API request tracing,
- durable audit logging,
- analytics enrichment and routing,
- server fingerprinting/grouping,
- alerting hooks,
- release health rollups,
- error mapping and canonical API error envelopes,
- incident linkage.

## 9B. Registry tables needed for long-term maintainability

Beyond event/error rows, a mature system should also maintain metadata registries so teams can evolve the framework safely.

### `event_catalog`

- `id`
- `event_name`
- `event_family`
- `owning_team`
- `feature_area`
- `schema_version`
- `privacy_class`
- `retention_policy`
- `sampling_policy`
- `status`

### `error_code_catalog`

- `id`
- `error_code`
- `error_category`
- `severity_default`
- `retryable_default`
- `user_visible_default`
- `runbook_url` nullable
- `owner_team`
- `notes` nullable

These registries stop the platform from becoming an ungoverned pile of ad hoc event names and inconsistent error codes.


---

## 10. Minimum robust implementation order

If you want a serious framework, build in this order:

1. **Shared identifiers and envelopes**
   - request id, trace id, session id, correlation id, error code, event schema version.
2. **Client logger + client error taxonomy**
   - structured events, breadcrumbs, local buffering, privacy redaction.
3. **Server ingestion APIs**
   - telemetry and error ingestion endpoints with schema validation.
4. **Canonical server-side storage**
   - `telemetry_event_stream`, `error_event`, `audit_log`, `request_trace`, `request_span`.
5. **Fingerprinting + alerting**
   - `error_fingerprint`, trigger rules, basic incident hooks.
6. **Derived health tables**
   - release health, service rollups, funnel facts.
7. **Warehouse / historical analytics**
   - long-horizon event exports and model-ready datasets.

---

## 11. Bottom line

For the app you are building, a robust implementation means:

- **client** = capture, buffer, redact, correlate, present, recover;
- **server** = ingest, validate, enrich, persist, group, alert, audit, and measure;
- **database/storage** = raw streams + grouped issues + trace tables + audit tables + derived health/funnel tables.

If you only build a local app logger and a couple of error enums, the framework will be too weak.
If you only build server logs without client diagnostics and breadcrumbs, you will miss the device-side truth.
A real social platform needs both halves working together.
