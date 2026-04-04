# Error framework audit

## Scope

This audit covers the currently implemented error framework across:

- iOS `PlatformCore` error types and presentation,
- iOS API client error conversion,
- server canonical error mapping and middleware response behavior,
- how to inspect the output produced by the framework.

## 1. Current strengths

### iOS strengths

The iOS side already has a meaningful shared error model:

- `AppErrorCode`, `ErrorCategory`, `RetryPolicy`, and `UserVisibilityPolicy` define a reusable error taxonomy.
- `AppError` is structured and carries correlation, retryability, severity, message, and metadata.
- `AppErrorClassifier` converts raw errors and `AppErrorConvertible` types into a stable shape.
- `ErrorReporter` sanitizes, stages, and uploads reports with breadcrumbs.
- `ErrorPresenter` maps `AppError.userVisibility` into UI presentation styles.
- `APIClientError` conforms to `AppErrorConvertible`, which keeps transport failures inside the shared framework.

### Server strengths

The server side also has a real canonical layer:

- server `AppError` carries code/category/severity/retry/user visibility/classification/status/validation details,
- `ErrorMapper` normalizes arbitrary thrown errors into canonical `AppError`,
- `ErrorMiddleware` emits structured logs, writes error events, and returns stable API envelopes,
- `APIErrorResponseEnvelope` gives clients a smaller safe contract,
- `X-Request-ID` and `X-Trace-ID` headers make correlation visible to clients.

## 2. Gaps / risks still present

### Gap A — Feature-specific error codes are still sparse

The shared `AppErrorCode` enums are useful, but most auth/signup feature failures still collapse into broad buckets like:

- `validationFailed`,
- `networkUnavailable`,
- `unknown`,
- `authSessionExpired`.

That is good enough for a first platform layer, but not ideal for long-term analytics or triage.

### Gap B — Presenter-level mapping still uses direct strings heavily

Many presenters still translate errors to user-facing strings locally.
That is acceptable, but it means some UX behavior is still presenter-owned instead of fully driven by `AppError` plus `ErrorPresenter`.

### Gap C — Server feature services still throw many raw `Abort` values

The server has a canonical mapper, but many feature services still throw `Abort(...)` directly.
This works because middleware maps them, but it means feature-level code/category specificity is weaker than it could be.

### Gap D — “How to inspect output” is not obvious from code alone

The framework exists, but developers need explicit guidance on where to look for:

- user-visible error output,
- JSON API error output,
- staged client crash/error output,
- server log/error-event output.

## 3. Recommended rules for future work

1. Prefer typed feature errors that convert into `AppError` instead of raw strings everywhere.
2. Add feature-specific error codes as pipelines mature.
3. Preserve validation details when the server knows exact invalid fields.
4. Use `ErrorPresenter` for consistent UI rendering where possible.
5. Keep correlation ids visible in both logs and responses.

## 4. How to see the output of the implemented framework

## A. In the app UI

You will see framework output through presenter-owned user-facing state:

- inline field errors,
- banners,
- blocking auth/session failures,
- retry/cooldown/expiry related messages.

Examples live in presenter mapping paths such as login and signup presenters.

## B. In client runtime objects

You can inspect:

- classified `AppError` values,
- `ErrorPresenter.presentationStyle(for:)`,
- staged crash/error reports via `ErrorReporter`,
- breadcrumb history captured before report staging.

## C. In API responses from the server

The server returns `APIErrorResponseEnvelope` JSON with:

- `errorCode`,
- `errorCategory`,
- `requestId`,
- `traceId`,
- `retryable`,
- optional `validationErrors`.

The response also includes:

- `X-Request-ID`,
- `X-Trace-ID`.

## D. In server logs and persisted diagnostics

`ErrorMiddleware` produces output in:

- structured server logs (`http.error`),
- persisted error events through `errorEventWriter`,
- correlated request/trace metadata.

## E. Practical “where do I look?” checklist

### If you are debugging a client-visible bug

Check:

1. presenter `errorMessage` / field error state,
2. classified `AppError`,
3. breadcrumbs and staged crash/error reports,
4. request/trace ids returned by the server.

### If you are debugging an API failure

Check:

1. JSON `APIErrorResponseEnvelope`,
2. `X-Request-ID` / `X-Trace-ID` headers,
3. server `http.error` log entry,
4. persisted server error event.

### If you are debugging a feature pipeline regression

Check:

1. presenter state transition telemetry,
2. interactor request failure/success telemetry,
3. server request trace + error event,
4. whether the backend contract changed without a client validation update.

## 5. Bottom-line audit verdict

The error framework is no longer just scaffolding.
It is a usable cross-layer system.

Current maturity:

- **Platform shape:** good
- **Cross-layer wiring:** good
- **Feature-specific precision:** moderate
- **Discoverability of output:** previously weak, improved by this audit doc
- **Long-term completeness:** not finished, but solid enough to apply across more features
