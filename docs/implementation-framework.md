# Observability / error implementation framework

## 1. Current repository reality

As of the current repository state, the observability and error work that has actually been committed is **documentation only**.

What is in the codebase now:

- `docs/architecture-audit.md`
- `docs/observability-error-framework.md`

What is **not** in the codebase yet:

- backend telemetry ingestion routes,
- backend tracing middleware,
- telemetry/error database migrations,
- iOS logging/error services,
- local telemetry outbox persistence,
- feature instrumentation in presenters/interactors,
- release health / alerting implementation.

So if someone says “all 9 implementation tasks were run,” that work is **not reflected in the current committed repository state yet**. The repo currently contains the framework design, not the runtime implementation.

## 2. What the documentation changed already

Even though runtime code has not changed yet, the documentation has changed the engineering baseline in important ways.

It now establishes that:

1. observability and error handling are full-stack systems,
2. the client and server both have responsibilities,
3. the system needs canonical schemas/tables instead of ad hoc logging,
4. feature pipelines must be instrumented end-to-end,
5. offline continuity, state transitions, retries, and sanitization are first-class concerns,
6. future implementation should follow a consistent ownership split across client platform code, infrastructure, and backend services.

This means future coding should be judged against the framework, not against informal logging habits.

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

### Runtime behavior changes committed

- None.

### Build/runtime breakage risk from current committed changes

- Extremely low, because the committed changes are documentation-only.
- The main risk is **process drift**: engineers may assume the framework is already implemented when it is only documented.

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
