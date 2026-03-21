# Observability / error implementation framework

## 1. Current repository reality

As of the current repository state, the observability and error framework is **partially implemented in runtime code**. The repo is no longer documentation-only.

What is in the codebase now:

- `docs/architecture-audit.md`
- `docs/observability-error-framework.md`
- `docs/observability-catalog.md`
- iOS PlatformCore observability services:
  - `ObservabilityCenter`
  - `AnalyticsEngine`
  - `DiagnosticsCenter`
  - `ErrorReporter`
- iOS local persistence stores for:
  - telemetry outbox,
  - breadcrumb ring buffer,
  - feature state snapshots,
  - retry operation queue,
  - crash staging reports
- iOS infrastructure instrumentation for:
  - network request lifecycle,
  - offline queue lifecycle,
  - realtime connection lifecycle,
  - session lifecycle,
  - navigation transitions,
  - authentication feature telemetry
- backend runtime pieces for:
  - telemetry ingestion routes,
  - request tracing middleware,
  - error middleware and error event persistence,
  - audit trail persistence,
  - telemetry/audit/request-trace/error database migrations

What is **not** complete in the codebase yet:

- end-to-end client upload of buffered telemetry/crash payloads to server ingestion routes,
- strict enforcement of the canonical event/error catalog across client and server,
- activation of the full advanced observability/error platform schema,
- broad feature-pipeline coverage beyond authentication and infrastructure-adjacent slices,
- release health dashboards, alert execution, and operational triage tooling.

So if someone says “the observability framework is fully implemented,” that is **not reflected in the current committed repository state yet**. The repo contains real observability foundations plus partial rollout, not a finished end-to-end platform.

## 2. What the repo has changed already

The engineering baseline now consists of both **documentation** and **runtime foundations**.

The repo already establishes that:

1. observability and error handling are full-stack systems,
2. the client and server both have responsibilities,
3. the system needs canonical schemas/tables instead of ad hoc logging,
4. feature pipelines must be instrumented end-to-end,
5. offline continuity, state transitions, retries, and sanitization are first-class concerns,
6. future implementation should follow a consistent ownership split across client platform code, infrastructure, and backend services.

This means future coding should be judged against the framework and the existing platform code, not against informal logging habits.

## 3. Summary of what has *actually* changed so far

### Code changes committed

- Added architecture guidance for `Domain`, `Infrastructure`, `PlatformCore`, `PlatformSystems`, and server alignment.
- Added a production-grade observability/error blueprint covering:
  - client responsibilities,
  - server responsibilities,
  - local client persistence stores,
  - server database tables,
  - event and error taxonomy,
  - feature-pipeline coverage,
  - rollout ordering.
- Added iOS observability runtime foundations:
  - shared telemetry contracts,
  - analytics and diagnostics services,
  - error classification and crash staging,
  - local persistence-backed telemetry/error stores.
- Added iOS infrastructure and feature instrumentation for request, session, routing, realtime, offline queue, and authentication flows.
- Added backend runtime foundations:
  - telemetry ingestion endpoints,
  - request tracing middleware,
  - error event persistence,
  - audit persistence,
  - baseline observability migrations and service wiring.

### Runtime behavior changes committed

- Client runtime can now create and persist structured telemetry, breadcrumbs, state-transition snapshots, retry operations, and crash staging records.
- Client infrastructure emits telemetry around request lifecycle, routing, session state, realtime behavior, and offline queue activity.
- Server runtime now accepts telemetry ingestion requests, persists request traces, records structured error events, and writes audit records.

### Build/runtime breakage risk from current committed changes

- Moderate rather than minimal, because the repo now includes active runtime observability code paths on both client and server.
- The main risk is **process drift and contract drift**:
  - engineers may still assume the system is docs-only when it is not,
  - or assume the framework is fully complete when major delivery, catalog-enforcement, and alerting work is still missing.

## 3B. Current rollout status snapshot

### Implemented foundations

- Shared client observability contracts and services.
- Client-local persistence stores for telemetry, diagnostics, retry, and crash staging.
- Client delivery outcome diagnostics for telemetry flushes and crash uploads.
- Infrastructure-first client instrumentation for networking, routing, session, realtime, and offline queue flows.
- Server telemetry ingestion routes plus request trace, audit, and error-event persistence.

### Partially implemented areas

- Feature telemetry beyond authentication and infrastructure-adjacent slices (now partially scaffolded for feed, explore, messaging, and commerce presenter/interactor flows).
- Shared canonical event/error taxonomy enforcement across runtime code.
- Advanced server observability schema is now wired into active startup migrations, and many downstream producers/consumers for supplemental analytics, alerting, release-budget, span, and incident tables are active, but the schema is still not fully saturated across all planned pipelines.

### Not implemented yet

- Release-health dashboards and richer destination-specific alert delivery/escalation integrations beyond the current PagerDuty/Slack webhook + logging server pipeline.
- Operational observability tooling beyond the current telemetry summary/release-health/dashboard/alert-evaluation/trigger-history/acknowledgement/error-fingerprint-triage/security-incident-triage/incident-timeline-inspection/user-error-case-triage/catalog-inspection/abuse-signal-triage/audit-log-inspection/request-trace-inspection/request-span-inspection/client-crash-report-inspection/client-diagnostic-snapshot-inspection/performance-metric-inspection/analytics-event-fact-inspection/analytics-session-fact-inspection/analytics-funnel-step-inspection/experiment-assignment-inspection/release-error-budget-inspection server surfaces.
- Full framework-wide feature coverage across feed, search, messaging, groups, commerce, notifications, profiles, recommendations, moderation, and background jobs.

## 4. The coding framework we should follow from now on

From this point forward, any observability/error-related code should be written under the following framework.

### Rule 1 — Contracts first

Before instrumenting features, define or extend shared contracts for:

- event envelopes,
- error envelopes,
- correlation ids,
- severity,
- privacy classes,
- stable error codes,
- event names.

No feature should invent its own incompatible telemetry structure.

### Rule 2 — Storage before emission

Before sending telemetry at scale, create the persistence targets first:

- backend event/error/audit tables,
- local client outbox and breadcrumb stores,
- indexes for request/session/trace/fingerprint joins.

If there is nowhere canonical to persist an event, that event design is incomplete.

### Rule 3 — Instrument infrastructure before screens

Instrumentation priority should be:

1. request pipeline,
2. realtime pipeline,
3. offline queue,
4. session lifecycle,
5. routing/navigation,
6. then feature presenters/interactors.

That gives maximum coverage with minimum duplication.

### Rule 4 — Views do not own telemetry schemas

SwiftUI views should forward user intent.
They should not become the place where raw event payloads are assembled.

Preferred ownership:

- View -> forwards intent
- Presenter -> emits UX/state transition telemetry
- Interactor -> emits operation lifecycle telemetry
- Infrastructure -> emits transport/storage/retry telemetry
- PlatformCore -> owns event/error models and reporting services

### Rule 5 — State transitions are first-class observability

Every major feature must have observable state transitions, not just error logs.

Examples:

- `loading -> loaded`
- `loading -> offline`
- `pendingUpload -> retryQueued`
- `retryQueued -> synced`
- `verificationPending -> verified`

If transitions are invisible, many real failures will be missed.

### Rule 6 — Offline and retry paths are mandatory instrumentation

Every network-dependent feature must emit telemetry for:

- request queued,
- retry scheduled,
- retry started,
- retry succeeded,
- retry exhausted,
- stale-cache fallback,
- conflict detected,
- conflict resolved / unresolved.

### Rule 7 — Sanitization and privacy must be observable

Since the wider project guidance emphasizes sanitization at every boundary, instrumentation must record:

- validation rejected,
- normalization applied,
- payload redacted,
- policy blocked,
- duplicate replay prevented,

without storing raw secrets or unsafe PII.

### Rule 8 — The server is the canonical truth layer

The client captures and buffers telemetry.
The server validates, enriches, deduplicates, persists, fingerprints, audits, and alerts on it.

The client is not the final source of truth for:

- audit trails,
- moderation decisions,
- error grouping,
- release health,
- cross-user analytics.

### Rule 9 — Every feature pipeline needs canonical event/error definitions

Before instrumenting a feature, define:

- event names,
- error codes,
- success/failure states,
- correlation ids,
- alerting relevance,
- retention/privacy class.

This should be done for:

- Auth
- Feed
- Explore/Search
- Messaging
- Groups
- Commerce
- Moodboards/Media
- Notifications
- Profiles/SocialGraph
- Recommendations/SearchIndexing
- Moderation/Safety
- Background jobs

### Rule 10 — No “done” claim without code evidence

A task is not considered implemented until the repository contains:

- code changes in the intended runtime folders,
- any required migrations,
- any required route/service wiring,
- validation commands or test evidence,
- updated docs if the architecture changed.

Documentation alone is not implementation.

## 5. Required implementation checklist for any future observability/error PR

Every future PR in this area should answer these questions explicitly.

### Backend checklist

- Did we add/update canonical event or error contracts?
- Did we add/update migrations?
- Did we register routes/services/middleware?
- Did we attach request/trace/session ids?
- Did we enforce redaction/privacy rules?
- Did we add error fingerprinting/audit behavior where required?

### Frontend checklist

- Did we use `PlatformCore` services rather than ad hoc logging?
- Did we persist unsent telemetry/errors locally if needed?
- Did we instrument state transitions and retry paths?
- Did we keep views thin and push telemetry logic to presenter/interactor/infrastructure layers?
- Did we avoid leaking DTO/network-specific structures into UI logic?

### Data checklist

- Is there a canonical table/store for the new event/error?
- Are join keys indexed?
- Are retention and privacy classes defined?
- Is the payload searchable where it needs to be searchable?
- Is oversized context split out of the hot row?

### Operations checklist

- Can this change be correlated through request/trace/session ids?
- Is there a meaningful fingerprint if it fails repeatedly?
- Is there an alerting or release-health implication?
- Will support/moderation/audit teams need visibility into it later?

## 6. What to verify right now before assuming anything is broken

Because the committed repo changes are docs-only, the main immediate verification steps are:

1. confirm there are no uncommitted runtime changes,
2. confirm the latest commit only touched docs,
3. confirm build/test status of runtime code has not regressed independently.

If future implementation work is added, then verification must expand to include:

- migration execution,
- route registration,
- ingestion endpoint tests,
- local persistence behavior,
- retry/offline behavior,
- event/error persistence assertions.

## 7. Bottom line

What you have **now** is a strong architecture/framework foundation.
What you do **not** yet have in the committed repo is the actual observability/error runtime platform.

So the correct summary is:

- the design framework now exists,
- the coding standard for future implementation is now clear,
- but the backend/frontend/database implementation still needs to be built and committed in code.
