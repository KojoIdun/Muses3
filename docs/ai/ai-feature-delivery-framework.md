# AI feature delivery framework

## Purpose

Use this framework when building or extending any feature in the app.
It turns the patterns we used in auth/signup verification into a reusable, AI-readable workflow that favors backend-contract alignment, deterministic state, safe error handling, and observable delivery.

## 1. Start from server truth, not UI assumptions

Before changing a client feature:

1. inspect the backend DTO/service/controller shape,
2. identify the authoritative fields and allowed enum/string values,
3. verify the client DTO matches that shape,
4. only then update presenter/interactor/view behavior.

### Required checks

- Which backend fields are authoritative?
- Are there documented allowed values like `email` / `phone` or `verify_identifier` / `username`?
- Does the client silently assume fallback values when the backend omits or changes something?
- Are timestamps, cooldowns, expiry windows, pagination cursors, or next-step fields server-authored?

### Rule

If a backend field controls routing, timers, or state progression, normalize and validate it at the first client boundary that consumes it.

## 2. Ownership split for app features

Use this ownership model consistently.

### View

The view should:

- render state,
- forward user intent,
- avoid building raw network payloads,
- avoid inventing telemetry/event schemas.

### Presenter

The presenter should:

- own screen state,
- map domain/interactor outcomes into UI-safe messages,
- emit user-intent and state-transition telemetry,
- validate backend-driven state before it becomes long-lived UI state,
- clean up timers/tasks when the feature leaves the active state.

### Interactor

The interactor should:

- own operation orchestration,
- normalize request inputs before transport,
- validate backend response values before passing feature state upstream,
- emit operation lifecycle telemetry,
- never expose raw transport details directly to views.

### Infrastructure / PlatformCore

These layers should own:

- transport,
- persistence,
- retries,
- shared error models,
- shared telemetry services,
- shared privacy/redaction concerns.

## 3. Contract-hardening checklist

Apply this checklist to any feature that talks to the backend.

### Request boundary

- trim and normalize user-entered strings,
- reject unsupported enum/string values before network,
- avoid sending ambiguous payload shapes,
- prefer one canonical format per field.

### Response boundary

- normalize backend strings once,
- validate supported values before storing them in long-lived state,
- do not silently map unknown server values to a default happy path,
- fail safely with a user-visible mismatch error when the contract is violated.

### Examples of backend-controlled values that must be validated

- route / next-step strings,
- verification channel names,
- role types,
- policy state,
- pagination cursors,
- experiment variants,
- media processing status,
- server timing fields.

## 4. Timer / async lifecycle rules

Any feature with timers, countdowns, polling, tasks, or subscriptions must follow these rules:

1. create timing state from backend-authored timestamps when available,
2. centralize start/stop/reset helpers,
3. cancel existing work before starting replacement work,
4. clear stale state when the feature leaves the relevant step/screen,
5. do not let old timers mutate later screens.

### Mandatory cleanup triggers

- success path completed,
- back navigation,
- route change,
- flow cancellation,
- expiry/reset path,
- object deinit.

## 5. Error framework usage rules

### Client-side

- throw typed errors where possible (`APIClientError`, feature validation errors, `AppErrorConvertible` errors),
- map technical errors to UI-safe strings in presenters,
- preserve retryability and visibility semantics in `AppError`,
- keep secrets and unsafe PII out of metadata.

### Server-side

- prefer canonical `AppError` / mapped `AbortError` responses,
- make HTTP status meaningful,
- include request/trace correlation in envelopes,
- preserve structured validation details where possible.

### Never do this

- silently downgrade unknown backend values into a happy-path default,
- put raw secrets in telemetry/error metadata,
- let views invent transport/error schemas.

## 6. Telemetry rules

Every feature should expose at least:

- screen entered,
- CTA tapped,
- validation failed,
- state transition changed,
- user-visible error shown,
- operation requested / succeeded / failed,
- retry scheduled if retries exist.

### State transitions matter

Instrument transitions like:

- `idle -> submitting`,
- `submitting -> failed`,
- `verify_pending -> verified`,
- `queued -> retrying -> synced`.

If you only record failures, you miss stuck or invalid transitions.

## 7. Definition of done for a feature slice

A feature change is not done until all of the following are true:

1. backend shape has been checked,
2. request and response boundaries are normalized/validated,
3. state ownership is correct,
4. timer/task lifecycle is safe,
5. user-visible error handling is deterministic,
6. telemetry exists for critical transitions and failures,
7. compile/tests/checks were actually run,
8. final summary can explain why the change should not break the contract.

## 8. Output surfaces: how to see framework results

When this framework is applied correctly, you should be able to observe output in these places:

### In the UI

- inline validation messages,
- banners / blocking auth errors,
- deterministic loading / success / failure states,
- countdown UI seeded from backend timestamps.

### In client runtime state

- presenter published properties,
- `AppError` classification and visibility,
- buffered diagnostics / crash staging / breadcrumb stores.

### In network responses

- stable JSON error envelopes,
- request/trace ids returned by the server,
- authoritative timing fields like `expiresAt` and `resendAvailableAt`.

### In server runtime output

- structured middleware logs,
- persisted error events,
- request traces,
- audit records,
- telemetry summaries/dashboards where implemented.

## 9. Fast implementation loop for AI agents

When implementing another feature, follow this exact sequence:

1. inspect backend DTO/controller/service shape,
2. inspect client DTO/API boundary,
3. identify state owner (view/presenter/interactor/infrastructure),
4. patch the full vertical slice in one coherent chunk,
5. compile focused files,
6. run diff checks,
7. summarize contract safety in the final response.

If no remaining unvalidated backend-controlled values, timer leaks, or presenter/interactor contract mismatches are found in the feature slice, the slice is ready to be considered finished.
