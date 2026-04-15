# Auth Production Readiness Audit (Server + iOS)

Date: 2026-04-09
Scope: `/server` and `/ios-app`

## Status update (2026-04-10)

The sections below are preserved as the original gap audit snapshot. Current auth implementation has moved forward and should be treated as the source of truth for active execution:

- JWT manager + JWT access middleware are implemented and wired for bearer access-token auth.
- `/auth/refresh` is refresh-family-only (legacy session-refresh compatibility paths were removed).
- Legacy refresh feature-flag scaffolding and legacy-focused refresh tests have been removed.
- `AuthGuardMiddleware` and protected auth route grouping are implemented.

When using this document for planning, prioritize the phased roadmap and current checklist state over the historical blocker wording below.

## Round execution note (2026-04-10, JWT session-id alignment for session management)

To keep protected session-management endpoints aligned with JWT-only auth behavior:

- Current-session derivation should come from validated JWT claims (`sid`) rather than bearer-token string equality against `sessions.token`.
- `/auth/sessions/revoke-others` should keep only the authenticated current session when JWT `sid` is available.
- `/auth/logout` should revoke by authenticated session id and revoke refresh-family rows for the same user.
- Missing/invalid JWT session identity should degrade deterministically without reintroducing legacy token-match fallback behavior.

### Enforcement update (2026-04-10)

- Session-management endpoints now require JWT-derived session identity (`sid`) for current-session operations.
- Missing/invalid JWT `sid` is treated as unauthorized rather than a permissive fallback path.
- Non-authenticatable bearer inputs must be non-mutating for session + refresh-family state.

### Issuance update (2026-04-11)

- Login and verification success flows now issue a JWT access token plus refresh-family token bundle.
- Response payload includes explicit access/refresh expirations so clients can follow server-authoritative token lifetimes.

### Contract update (2026-04-12)

- Login/verify auth response payload is now JWT-only (`accessToken`, `accessTokenExpiresAt`, `refreshToken`, `refreshTokenExpiresAt`) with no legacy `token`/`expiresAt` mirrors.
- Regression coverage now asserts legacy response keys are absent so future rounds do not reintroduce old session-token response behavior.

### Session model update (2026-04-12)

- Session-row issuance no longer relies on legacy bearer-token semantics; server now mints explicit internal `ssh_v1` session handles for `sessions.token`.
- Added format/parsing tests to prove internal session handles are structurally distinct from refresh-family tokens and legacy token shapes.

### Route-contract validation update (2026-04-12)

- Added route-level regression coverage for `/auth/login` and `/auth/verify` to assert legacy response keys (`token`, `expiresAt`) remain absent at HTTP boundary payloads.
- Coverage includes both authenticated success and verification-required login paths to prevent accidental legacy-key reintroduction during service/controller refactors.

### JWT key-id validation update (2026-04-12)

- JWT verification now treats invalid key IDs as `invalidKeyID` and unknown but well-formed key IDs as `unknownKeyID`.
- Verifier no longer falls back to active signing secret when token header specifies an unknown key ID, preventing silent key-mismatch acceptance.

### Refresh bundle contract update (2026-04-12)

- Refresh rotation service entrypoint has been renamed to `rotateAuthTokenBundle` to reflect JWT+refresh-family semantics and avoid legacy session-token naming drift.
- Added refresh bundle contract coverage asserting service + route outputs remain JWT/refresh-only and invalid refresh attempts remain non-mutating.

### JWT configuration validation update (2026-04-12)

- JWT issue/verify paths now validate active signing secret and previous-key map configuration before processing tokens.
- Invalid previous-key identifiers/secrets now fail fast with explicit errors to prevent ambiguous runtime fallback behavior during rotation windows.

### Refresh sid-correlation update (2026-04-12)

- Refresh rotation now fails fast if rotated refresh-row id is unavailable instead of silently minting JWTs with synthetic fallback IDs.
- Added contract tests that assert refresh-issued JWT `sid` correlates to the active persisted refresh-family row id and that replayed refresh tokens leave no active family rows.

### Middleware fail-closed validation update (2026-04-12)

- Added middleware boundary regressions proving invalid JWT signing configuration does not authenticate requests.
- Coverage now explicitly asserts anonymous passthrough for blank active secret and malformed previous-key configuration cases.

### Configurable bearer-failure enforcement update (2026-04-12)

- Added `JWT_BEARER_FAILURE_MODE` config parsing to allow controlled rollout between compatibility passthrough and strict unauthorized behavior.
- JWT middleware now supports strict `401` responses for invalid bearer JWTs (malformed/signature/config validation failures) when mode is set to `unauthorized`/`reject`.
- Added regression tests proving scope-mismatch behavior remains anonymous to preserve composable route-level authorization patterns.

### Token-only strict bearer update (2026-04-12)

- Added `unauthorizedTokenOnly` mode to support incremental rollout where only token-integrity and JWT-configuration failures produce `401`.
- Added explicit JWT validation-failure classification in `JWTManager` to separate integrity/config failures from claim/timing failures.
- Added middleware regression coverage proving token-only strict mode preserves anonymous behavior for issuer/timing mismatches while still rejecting malformed/signature-invalid/config-invalid tokens.

### JWT failure telemetry metadata update (2026-04-12)

- JWT validation failure kinds now expose stable telemetry labels for logging/analytics consumption.
- JWT middleware now writes `jwt_validation_failure_kind` and `jwt_bearer_failure_mode` into request logging metadata when bearer validation fails.
- Added regression coverage proving metadata values for malformed/claim/timing failures while preserving existing auth passthrough semantics where configured.

### JWT failure-code telemetry update (2026-04-12)

- Added stable JWT validation failure-code mapping (e.g., `malformed_token`, `issuer_mismatch`, `expired`, `invalid_previous_signing_secret`) for analytics/alert routing.
- JWT middleware now records `jwt_validation_failure_code` alongside existing failure kind/mode metadata.
- Added regression tests proving failure-code emission and confirming existing rejection/passthrough behavior remains unchanged.

### JWT telemetry-level control update (2026-04-12)

- Added `JWT_FAILURE_TELEMETRY_LEVEL` parsing with supported levels: `none`, `kind`, and `kindAndCode` (`full`/`detailed` alias).
- JWT middleware now shapes failure metadata according to the configured telemetry level while preserving bearer auth decision logic.
- Added config + middleware regression tests proving telemetry suppression/partial/full emission behavior without changing authentication outcomes.

### JWT startup validation control update (2026-04-12)

- Added `JWT_STARTUP_VALIDATION_MODE` (`off`/`warn`/`fail`) to control proactive startup-time JWT configuration validation.
- Bootstrap now validates JWT configuration at startup using the selected mode, enabling deterministic fail-fast in strict environments.
- Added tests proving off/warn compatibility and fail-mode blocking for invalid signing/previous-key configuration.

### Auth rate-limit policy contract update (2026-04-12)

- Auth limiter middleware now supports per-path and prefix policies via parsed policy maps (for staged endpoint-specific throttling).
- Middleware responses now include deterministic auth limiter decision headers (`X-Auth-RateLimit-Remaining`, `X-Auth-RateLimit-Reset`) and `Retry-After` on `429`.
- Added middleware/store regression tests proving default policy behavior, exact/prefix overrides, and stable `429` payload contract.


### Auth limiter backend rollout update (2026-04-12)

- Added explicit auth limiter backend selection parsing with Redis-intent configuration normalization (`AUTH_RATE_LIMIT_REDIS_URL`, `AUTH_RATE_LIMIT_REDIS_KEY_PREFIX`).
- Auth limiter middleware now depends on a backend abstraction so current in-memory behavior is preserved while Redis adapter implementation is staged.
- When Redis is requested without URL, server logs a deterministic fallback reason and remains on in-memory behavior to avoid startup/request-path breakage.
- When Redis configuration is present, backend selection enters a deferred-Redis shim mode that currently mirrors in-memory semantics until the concrete Redis storage adapter lands.

### Auth route-limiter wiring update (2026-04-12)

- Added config-driven auth limiter wiring controls in app config (`AUTH_RATE_LIMIT_ENABLED`, default/policy window/limit values, backend/Redis env normalization).
- Auth controller now applies auth limiter middleware to public `/auth/*` routes only when explicitly enabled, keeping existing behavior unchanged by default.
- Added regression tests proving default-off compatibility and deterministic enabled-mode enforcement with policy overrides.

### Auth limiter profile preset update (2026-04-12)

- Added auth limiter profile presets (`conservative`, `strict`, `custom`) via `AUTH_RATE_LIMIT_PROFILE` with deterministic fallback to conservative.
- Added explicit policy precedence for middleware wiring: `AUTH_RATE_LIMIT_POLICIES` overrides profile presets, while `custom` profile without explicit policies yields no profile defaults.
- Added regression tests proving conservative/strict profile threshold behavior and explicit override precedence while preserving default-off compatibility.

### Global limiter backend parity update (2026-04-12)

- Added global limiter backend selector and Redis-intent config normalization (`GLOBAL_RATE_LIMIT_BACKEND`, `GLOBAL_RATE_LIMIT_REDIS_URL`, `GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX`).
- Global limiter now supports deterministic fallback when Redis backend is requested without URL and a deferred-Redis shim mode when URL is present.
- Added regression tests for backend parsing, Redis config normalization, deferred/fallback behavior, and header contract stability to prove non-breaking in-memory parity.

### Global limiter config centralization update (2026-04-12)

- Added centralized global limiter config parsing in `AppConfig.RateLimit` (`GLOBAL_RATE_LIMIT_ENABLED`, limit/window defaults, exempt-path parsing, backend/Redis env normalization).
- Global limiter middleware now supports explicit exempt-path controls (exact + prefix `*`) and disable switch for safe staged rollout.
- Added regression tests proving disabled passthrough, exempt-path bypass, and deterministic 429 enforcement on non-exempt routes.

### Global limiter exemption normalization update (2026-04-12)

- Added exemption-path normalization and deduplication safeguards for global limiter config parsing (leading slash normalization, trailing slash trimming, wildcard sanitation).
- Global limiter middleware now normalizes request + exemption paths before exact/prefix checks to avoid mismatch drift from trailing-slash variants.
- Added regressions proving malformed wildcard entries are ignored, duplicate exemptions collapse safely, and exempt routes remain pass-through under normalized matching.

### Global limiter subject-mode update (2026-04-12)

- Added configurable global limiter subject derivation strategy (`GLOBAL_RATE_LIMIT_SUBJECT_MODE`) to support safer rollout between forwarded-header-aware and remote-only subject keying.
- Added explicit forwarded-header trust control (`GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR`) so deployments can disable `X-Forwarded-For` influence when edge trust is not guaranteed.
- Added regressions proving default behavior compatibility plus deterministic enforcement under trust-disabled and remote-only modes.

### Auth limiter subject-mode update (2026-04-12)

- Added auth limiter subject derivation controls (`AUTH_RATE_LIMIT_SUBJECT_MODE`) to support staged rollout between remote-only and forwarded-header-aware subject keying.
- Added auth forwarded-header trust toggle (`AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR`) with default false to avoid implicit spoofable-header dependence.
- Added regressions proving default remote-only compatibility and deterministic behavior for forwarded trusted and trust-disabled modes.

### Auth limiter exemption normalization update (2026-04-12)

- Added auth limiter exemption-path parsing (`AUTH_RATE_LIMIT_EXEMPT_PATHS`) with normalization/dedup safeguards (leading slash normalization, trailing slash trimming, wildcard sanitation).
- Auth limiter middleware now supports normalized exact/prefix exemption checks before evaluating limiter buckets.
- Added regressions proving exempt-route bypass behavior and safe fallback enforcement when exemption config is invalid.

### Auth limiter bypass-header observability update (2026-04-12)

- Added optional exempt-route bypass observability header control (`AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS`) for staged diagnostics.
- Auth limiter now emits `X-Auth-RateLimit-Bypass: true` only for exempt-route bypasses when explicitly enabled.
- Added regressions proving default header-shape compatibility and no bypass-header leakage onto non-exempt enforced routes.

## Critical blockers

1. **Header-based actor spoofing is enabled globally**
   - `AuthenticatedActorMiddleware` trusts `x-actor-id` and `x-actor-type` from request headers and marks the request authenticated.
   - This middleware is applied globally in `configure.swift`.
   - This allows request forgery/impersonation unless an upstream trusted gateway strips and injects these headers.

2. **JWT auth path is not implemented**
   - `JWTManager.swift` is empty.
   - `JWTMiddleware.swift` contains only the header actor middleware (not JWT verification).
   - Current auth model is opaque bearer session token stored in DB, not JWT.

3. **Auth guard middleware is not implemented**
   - `AuthGuardMiddleware.swift` is empty.
   - Route-level hard protection consistency cannot be guaranteed from middleware.

4. **No refresh-token / rotation flow**
   - Session model is single opaque token with expiry.
   - No refresh endpoint, no rotation strategy, no token family/reuse-detection semantics.

5. **Session token appears stored in plaintext at rest**
   - `sessions.token` stored as raw string (unique indexed), not hashed.
   - DB compromise would expose active bearer tokens.

6. **Auth-specific rate limit middleware exists but is not wired**
   - `AuthRateLimitMiddleware` + `AuthRateLimitStore` implemented.
   - Not registered in bootstrap path.

## High-priority gaps

1. **In-memory rate limiting only (single-node semantics)**
   - `GlobalRateLimiter` uses in-memory actor store.
   - Multi-instance deployments will have per-instance limits and inconsistent enforcement.

2. **App lifecycle manager is stubbed**
   - `AppLifecycleManager.swift` has no implementation.
   - No centralized auth/session + network behavior on background/foreground transitions.

3. **Offline queue abstraction is stubbed**
   - `PlatformCore/Storage/OfflineQueue.swift` is empty.
   - There are retry stores and offline telemetry events, but no cohesive queue orchestration layer shown.

4. **No explicit session restoration flow at app launch**
   - Session manager persists token, but no clear bootstrap restore/revalidate flow is visible.
   - `Muses3App` initializes `SessionManager(initialSession: nil)` and routes from runtime session state.

5. **No automatic handling for 401 to force teardown/reauth**
   - API client maps 401/403 to errors.
   - No visible central policy to end local session on unauthorized responses.

6. **No explicit logout endpoint in auth controller**
   - Session revoke endpoints exist, but no simple `POST /auth/logout` for current session invalidation and client contract symmetry.

## Medium-priority hardening opportunities

1. **Token binding/device metadata**
   - Session list has created/lastSeen/revoked fields, but no visible user-agent/device fingerprint/IP metadata used for anomaly detection.

2. **CSRF not applicable for bearer-mobile pattern, but CORS/transport trust assumptions should be explicit**
   - Ensure no cookie auth fallback and enforce HTTPS-only ingress/proxy headers at edge.

3. **Background behavior is observability-focused, not auth/offline-queue focused**
   - `scenePhase` hooks currently call observability lifecycle methods.
   - No visible auth refresh/revalidation or queue replay trigger tied to lifecycle transitions.

4. **Session expiry policy may be simplistic**
   - Static 24-hour expiry in token generator.
   - Consider idle timeout + absolute max + risk-based step-up.

## What appears present and good

1. **Server-side session revocation model exists** (revoke one/others/all).
2. **Session concurrency limit exists** (`MAX_CONCURRENT_SESSIONS`).
3. **Verification flows include cooldown + max-attempt protections**.
4. **Client token storage uses Keychain instead of UserDefaults**.
5. **Client attaches bearer token only when endpoint requires authorization**.

## Production-readiness minimum checklist (suggested order)

1. Remove or strictly gate header-based actor authentication to trusted internal environments only.
2. Implement one canonical auth strategy:
   - Either keep opaque DB-backed sessions and remove JWT stubs, or
   - Implement verified JWT + refresh token flow with rotation.
3. Hash session tokens in DB (store token hash only, compare hash on inbound token).
4. Wire auth-specific rate limits on sensitive routes (login/verify/resend/signup start).
5. Move global rate limiting to shared store (Redis) for multi-instance consistency.
6. Implement `AuthGuardMiddleware` and apply systematically to protected routes.
7. Add explicit lifecycle orchestration for background/foreground (session validation + replay scheduling).
8. Build/finish offline queue orchestration (enqueue, replay policy, dead-letter handling, observability).
9. Add startup session restore + revalidation flow.
10. Add centralized 401 policy (clear session, route to auth, optionally attempt refresh if designed).

## Phased execution roadmap (JWT + rotating refresh)

### Delivery principles

- **No dead ends**: Build shared auth/lifecycle/offline primitives once, then consume in every future feature slice.
- **Single canonical path**: Keep server auth on one JWT + refresh-family contract; avoid dual-stack behavior.
- **Progressive enforcement**: Observe -> soft-enforce -> hard-enforce to reduce production risk.
- **Kill switches**: Every risky enforcement path ships behind flags.

### Sequencing dependency graph

```text
P0 Threat controls + architecture decision
 ├─ D1: Remove header spoofing trust
 ├─ D2: Canonical token architecture contract
 └─ D3: Route protection model (AuthGuard + route groups)
        ↓
P1 Server auth core (JWT + refresh rotation)
 ├─ D4: JWT manager + JWT middleware
 ├─ D5: Refresh family schema + hashed refresh persistence
 ├─ D6: /auth/refresh + /auth/logout + reuse detection
 └─ D7: Auth/global rate limiting on shared Redis
        ↓
P2 Client auth core
 ├─ D8: Session bootstrap restore/revalidate
 ├─ D9: Centralized 401 handling + single-flight refresh
 └─ D10: Lifecycle manager implementation (foreground/background auth orchestration)
        ↓
P3 Offline and cross-slice resiliency
 ├─ D11: Unified offline queue coordinator + idempotency envelope
 ├─ D12: Replay gating on valid auth + dead-letter policy
 └─ D13: Shared authenticated API client abstraction for all slices
        ↓
P4 Hardening + observability + strict enforcement
 ├─ D14: Device/session metadata + anomaly hooks
 ├─ D15: Layered session lifetime policy (idle + absolute + step-up)
 └─ D16: Hard-enforcement ship gates and cleanup of deprecated auth paths
```

### Rollout safety order (must-follow)

1. **Schema + contract first**
   - Keep refresh-family schema and metadata authoritative for rotation.
2. **JWT-only validation**
   - Server accepts JWT access + refresh-family tokens only on auth paths.
3. **Client cutover phase**
   - iOS uses refresh flow + centralized 401 handling.
4. **Progressive rollout**
   - Canary -> ramp with auth SLO monitoring.
5. **Cleanup**
   - Remove dead auth code and stale migration notes once rollout is stable.

### Phase-by-phase plan with ship gates

#### Phase 0 (Week 1): Threat controls + architecture lock

**Scope**
- Disable external trust of `x-actor-id`/`x-actor-type`.
- Finalize canonical JWT + rotating refresh contract.
- Implement/authenticate route grouping policy baseline.

**Dependencies**
- None.

**Ship gate**
- Security regression tests pass:
  - Header spoofing cannot authenticate requests.
  - Protected routes reject anonymous traffic.
- Architecture RFC approved (claim set, token TTLs, rotation invariants, reuse behavior).

#### Phase 1 (Weeks 2–3): Server auth core

**Scope**
- Implement JWTManager and JWT verification middleware.
- Add refresh token family schema with hashed token persistence.
- Implement `/auth/refresh`, `/auth/logout`, reuse detection revoking token family.
- Move rate limiting to Redis and wire auth-specific limiter to sensitive endpoints.

**Dependencies**
- Phase 0 complete.

**Ship gate**
- Contract tests pass for:
  - Login -> access+refresh issue,
  - Refresh rotation,
  - Replay/reuse detection family revocation,
  - Logout invalidates active family.
- Load tests show consistent rate limiting across multi-instance deployment.
- Key rotation smoke test passes (active + previous key window).

#### Phase 2 (Weeks 3–4): iOS auth core cutover

**Scope**
- Implement session bootstrap restore/revalidate at launch.
- Implement centralized 401 handling with single-flight refresh and one retry.
- Implement `AppLifecycleManager` orchestration for auth checks on foreground/background.
- Wire forced signout behavior on refresh failure.

**Dependencies**
- Phase 1 endpoints and contracts stable.

**Ship gate**
- Mobile integration tests pass for:
  - Cold start with valid refresh,
  - Expired/revoked refresh -> deterministic signout,
  - Concurrent 401s trigger one refresh only,
  - Foreground resume recovers via refresh.
- No navigation deadlocks on auth transitions.

#### Phase 3 (Weeks 4–5): Offline + idempotency resiliency

**Scope**
- Implement unified offline queue coordinator.
- Add idempotency envelope support for replayable writes.
- Gate replay on valid auth and connectivity.
- Add dead-letter handling with diagnostics and operator visibility.

**Dependencies**
- Phase 2 lifecycle + auth state hooks.

**Ship gate**
- Replay correctness tests pass:
  - No duplicate server-side writes under retries,
  - Failed operations progress to dead-letter with reason,
  - Queue survives background/foreground + app restart.

#### Phase 4 (Weeks 5–6): Hardening + strict enforcement

**Scope**
- Add device/session metadata and anomaly hooks.
- Implement layered session policy (idle timeout + absolute max + step-up).
- Enforce strict transport/CORS/proxy trust assumptions.
- Remove deprecated auth paths and plaintext token remnants.

**Dependencies**
- Phases 1–3 stable in production canary.

**Ship gate**
- Zero deprecated auth-path traffic for defined soak window.
- Security checklist pass:
  - Hashed token persistence only,
  - JWT-only auth path,
  - Redis-backed rate limits active,
  - Route guard coverage complete.
- Incident rollback runbook validated in staging.

### Cross-slice compatibility blueprint

- **Single Auth SDK surface on iOS**
  - Future slices use one authenticated client wrapper (token attach, refresh/retry, telemetry).
- **Single server route-security template**
  - Future modules declare public/authenticated/privileged groups explicitly.
- **Shared idempotency contract**
  - Any future replayable write endpoint accepts idempotency key and deterministic conflict response.
- **Shared auth observability schema**
  - Token refresh, reuse detection, forced signout, replay outcomes all emit standard events.

### Rollout strategy by environment

1. **Dev**: JWT + refresh-family-only with verbose telemetry.
2. **Staging**: canary users on production-equivalent JWT refresh path.
3. **Prod canary (1–5%)**: monitor auth failure SLOs.
4. **Prod ramp**: 25% -> 50% -> 100% with rollback checkpoints.
5. **Post-soak cleanup**: remove stale docs/tests/migrations tied to deprecated paths.

### Operational ship metrics (required)

- Login success rate, refresh success rate, forced signout rate.
- Reuse-detection incidents and false positive rate.
- 401 retry recovery rate (client).
- Offline replay success/failure/dead-letter rates.
- Rate-limit trigger rates by endpoint and actor type.
- P95/P99 auth endpoint latency under load.

### Rollback plan (must exist before hard enforcement)

- Feature flags:
  - `AUTH_ENABLE_REFRESH_ROTATION` (server)
  - `IOS_AUTH_USE_REFRESH_FLOW` (client)
- Emergency rollback sequence:
  1. Disable strict reuse revocation if false positives spike.
  2. Disable client auto-refresh retry loop.
  3. Keep audit logging on for forensic traceability.

## Detailed execution playbooks by phase (what to do to finish each item)

### Phase 0 detailed playbook (Threat controls + architecture lock)

#### D1. Remove header spoofing trust
**What to implement**
- Delete external authentication behavior that reads `x-actor-id` / `x-actor-type` from request headers.
- Keep actor injection only for explicitly internal routes, protected by private network controls and signed service credentials.

**How to complete**
1. In middleware, remove header parsing for external request pipeline.
2. Add `InternalServiceAuthMiddleware` (separate route group only) if service impersonation is needed.
3. Add regression tests proving spoofed headers do not authenticate public requests.

**Done when**
- Public routes ignore actor headers.
- Security tests fail if header spoofing is reintroduced.

#### D2. Canonical auth contract RFC
**What to implement**
- A signed-off contract describing JWT access token claims, refresh rotation semantics, reuse detection policy, TTLs, and revocation model.

**How to complete**
1. Define claim schema (`sub`, `sid`, `jti`, `iat`, `exp`, `scope`, `ver`).
2. Define refresh family invariants (one-time refresh token, family revocation on reuse).
3. Define error contract and client behaviors (`invalid_token`, `token_expired`, `refresh_reuse_detected`).
4. Publish RFC in repo docs and link to implementation tickets.

**Done when**
- Backend + iOS teams have one approved contract and no conflicting interpretations.

#### D3. Route protection model baseline
**What to implement**
- Deterministic route grouping with explicit auth guard coverage.

**How to complete**
1. Define route registration helpers: `public`, `authenticated`, `privileged`.
2. Mount all existing routes through one helper (no direct bypass registration).
3. Add route-audit test that enumerates route table and asserts required middleware per group.

**Done when**
- Every protected endpoint is programmatically validated as guarded.

### Phase 1 detailed playbook (Server auth core)

#### D4. JWT manager + middleware
**What to implement**
- Production JWT issue/verify path with key rotation support.

**How to complete**
1. Implement signer/verifier with active + previous key IDs.
2. Enforce issuer/audience/algorithm validation and clock-skew tolerance.
3. Hydrate request auth context from verified claims only.
4. Add key-rotation operational docs and startup checks for missing keys.

**Done when**
- Valid JWTs authenticate; forged/expired/mismatched JWTs are rejected in tests.

#### D5. Refresh family schema + hashed persistence
**What to implement**
- Add DB tables for refresh token families/events and hash-based token lookup.

**How to complete**
1. Add migration for `refresh_token_families` and `refresh_token_events`.
2. Persist refresh token hash + metadata, never plaintext.
3. Add indexes for user/family/token-jti lookup paths.
4. Add data-retention policy fields (`revoked_at`, `reason`, `expires_at`).

**Done when**
- DB contains no raw refresh token values and refresh operations are index-backed.

#### D6. `/auth/refresh` + `/auth/logout` + reuse detection
**What to implement**
- Rotation endpoint, logout endpoint, and replay-reuse incident handling.

**How to complete**
1. `/auth/refresh`: verify presented refresh token hash, rotate to new token, issue new JWT.
2. Atomically mark old token consumed before minting new one.
3. If consumed token reused, revoke entire family and emit security audit event.
4. `/auth/logout`: revoke current family/token idempotently.

**Done when**
- Rotation, logout, and reuse revocation pass integration tests including concurrency races.

#### D7. Redis-backed rate limiting + auth endpoint wiring
**What to implement**
- Shared, multi-instance consistent limiter for both global and auth-sensitive endpoints.

**How to complete**
1. Implement Redis atomic counters with TTL windows.
2. Wire auth limiter policies to login/verify/resend/signup/refresh.
3. Return consistent limit headers and retry hints.
4. Add per-endpoint policy table and operational tuning knobs via env/config.

**Done when**
- Horizontal scaling no longer changes rate-limit behavior.

### Phase 2 detailed playbook (iOS auth cutover)

#### D8. Session bootstrap restore/revalidate
**What to implement**
- Deterministic app-launch auth restoration using refresh revalidation.

**How to complete**
1. Add `SessionBootstrapService` that runs before root-route finalization.
2. On cold start: read secure token material, call refresh endpoint, create runtime session on success.
3. On failure: clear auth storage and route to landing.
4. Handle offline startup with explicit temporary state (`authPendingRevalidation`).

**Done when**
- Launch behavior is deterministic for valid, expired, revoked, and offline states.

#### D9. Centralized 401 handling + single-flight refresh
**What to implement**
- Shared transport policy that handles unauthorized errors uniformly.

**How to complete**
1. Add one single-flight refresh coordinator to dedupe concurrent 401 refresh attempts.
2. Retry each failed request at most once after successful refresh.
3. If refresh fails, terminate session and route to auth.
4. Instrument with metrics for recovery rate and loop prevention.

**Done when**
- Concurrent unauthorized bursts do not trigger refresh storms or infinite retries.

#### D10. AppLifecycleManager orchestration
**What to implement**
- Central lifecycle brain for auth checks, queue replay gating, and telemetry sync.

**How to complete**
1. On foreground: check token staleness, refresh if needed, then replay eligible operations.
2. On background: flush telemetry, persist queue state, stop replay workers safely.
3. Integrate scenePhase callbacks to this manager only (single orchestration path).

**Done when**
- Lifecycle behavior is consistent regardless of entry screen.

### Phase 3 detailed playbook (Offline + resiliency)

#### D11. Unified offline queue coordinator
**What to implement**
- One queue abstraction for retryable client operations.

**How to complete**
1. Define operation envelope (`operationName`, `payload`, `idempotencyKey`, `attemptCount`, `nextRetryAt`).
2. Implement enqueue/dequeue/retry/backoff/dead-letter flows.
3. Back with persistent store already present in platform storage.

**Done when**
- All retryable auth-adjacent client writes pass through one queue API.

#### D12. Replay gating + dead-letter policy
**What to implement**
- Safe replay semantics tied to auth/connectivity validity.

**How to complete**
1. Replay only when network reachable and auth state valid.
2. Use bounded retries with exponential backoff and jitter.
3. On terminal failure, move to dead-letter with structured reason code.
4. Surface dead-letter diagnostics in internal debug tooling.

**Done when**
- No silent drop of queued operations and no unbounded retry loops.

#### D13. Shared authenticated client abstraction for future slices
**What to implement**
- A reusable iOS transport layer for all future features.

**How to complete**
1. Build `AuthenticatedAPIClient` wrapper exposing standardized request API.
2. Encapsulate token attach, 401 handling, refresh, retry, telemetry, idempotency headers.
3. Migrate current auth slice calls first, then require all new slices to use wrapper.

**Done when**
- New feature slices can onboard without re-implementing auth/network control flow.

### Phase 4 detailed playbook (Hardening + strict enforcement)

#### D14. Device/session metadata + anomaly hooks
**What to implement**
- Trusted metadata for account security and user session visibility.

**How to complete**
1. Capture device/app/version/ip-hash metadata at login and refresh.
2. Track last-seen deltas and suspicious change events.
3. Add anomaly audit events and optional user notifications for unusual sign-ins.

**Done when**
- Session inventory and anomaly signals are available for security operations.

#### D15. Layered session lifetime policy
**What to implement**
- Idle timeout + absolute max lifetime + optional step-up challenges.

**How to complete**
1. Enforce absolute and idle boundaries in refresh endpoint.
2. Add policy version to claims/session metadata for future migration.
3. Add step-up hook API for sensitive operations.

**Done when**
- Session lifetime behavior is explicit, test-covered, and configurable.

#### D16. Strict enforcement + cleanup
**What to implement**
- Complete removal of deprecated auth paths after safe cutover.

**How to complete**
1. Verify zero deprecated-path traffic for defined soak window.
2. Flip flags to JWT-only + rotated refresh enforcement.
3. Drop deprecated token columns/middleware/routes.
4. Keep rollback path documented until post-soak closure.

**Done when**
- Production uses only hardened auth path, with no stale compatibility code.

## Per-phase checklist of deliverables

### Phase 0 deliverables
- Security tests for header spoofing.
- Auth contract RFC merged.
- Route-group auth coverage test merged.

### Phase 1 deliverables
- JWT issue/verify implementation.
- Refresh family tables + migration runbook.
- Refresh/logout endpoints + reuse-detection audits.
- Redis limiter deployment and policy table.

### Phase 2 deliverables
- Session bootstrap service integrated at launch.
- 401 single-flight refresh behavior in shared client path.
- Lifecycle manager controlling foreground/background auth behavior.

### Phase 3 deliverables
- Offline queue coordinator + replay policy.
- Idempotency key propagation for replayable writes.
- Dead-letter introspection + telemetry dashboards.

### Phase 4 deliverables
- Session metadata + anomaly detection hooks.
- Layered session lifetime policy activated.
- Deprecated-path removal + post-cutover validation report.

## Phase exit criteria template (use before promotion)

For each phase, promotion requires:
1. **Implementation complete**: all listed deliverables merged.
2. **Automated verification**: unit/integration/security tests green.
3. **Operational readiness**: dashboards + alerts + runbooks updated.
4. **Rollback ready**: feature flags and rollback sequence tested in staging.
5. **Sign-off**: backend lead, iOS lead, and security reviewer approval.

### Global bypass-header compatibility proof expansion (2026-04-12)

- Expanded global limiter regression coverage to prove bypass observability remains opt-in and non-breaking.
- Added disabled-mode proof that bypass headers are never emitted when global limiting is off, even if bypass emission config is enabled.
- Added exact trailing-slash and wildcard exempt-route proof that `X-RateLimit-Bypass: true` appears only for exempt requests when explicitly enabled.
- Added non-exempt throttling proof that `X-RateLimit-Bypass` is absent on both allowed and `429` responses while existing throttle payload/header contract remains intact (`Retry-After`, `{"error":"rate_limit_exceeded"}`).
- Added boolean alias coverage for bypass-header config parsing so rollout env values align with existing app-config conventions (`true/false`, `1/0`, `yes/no`, `on/off`).
- Added regression proving invalid wildcard-only exempt config does not create false-positive bypass observability markers.
- Added regression proving forwarded-header subject derivation behavior remains unchanged by bypass observability settings.

### Auth/global bypass-reason observability parity update (2026-04-12)

- Added dedicated opt-in reason-header config flags:
  - `AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS`
  - `GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS`
- Auth and global limiter middleware now emit reason headers (`...Bypass-Reason: exempt_path`) only when:
  1) exempt-route bypass marker emission is enabled, and
  2) reason-header emission is explicitly enabled.
- Added config parsing regressions for defaults, aliases, and unknown-value fallback to preserve deterministic env behavior.
- Added middleware wiring regressions proving no reason-header leakage on non-exempt or bypass-disabled paths, preserving existing response/header contracts by default.

### Bypass-reason non-leakage hardening update (2026-04-13)

- Expanded auth/global limiter regressions to prove bypass reason headers do not leak onto non-exempt enforced paths (`200` and `429` cases).
- Added disabled-limiter regressions proving bypass reason headers are absent even when bypass observability env flags are enabled.
- Refactored middleware exempt-path flow to evaluate exemption once per request for consistency/readability while preserving existing enforcement and header behavior.
- Preserved default rollout safety: bypass and reason headers remain opt-in and existing response contracts remain unchanged by default.
- Added explicit config-alias regressions for bypass-reason flags to maintain deterministic parse behavior across rollout env variants.
- Added auth-limiter non-exempt-path proof (`200` then `429`) that bypass reason headers remain absent while rate-limit enforcement headers and payload remain intact.
- Added global-limiter non-exempt-path proof (`200` then `429`) that bypass reason headers remain absent while rate-limit enforcement headers and payload remain intact.
- Added disabled-limiter proof for auth/global that bypass reason headers remain absent even if both bypass observability toggles are set true.

### Bypass observability matrix revalidation update (2026-04-13)

- Added deterministic matrix regression coverage for exempt-route bypass observability in both auth and global limiters across all four flag combinations:
  - bypass=false, reason=false
  - bypass=true, reason=false
  - bypass=false, reason=true
  - bypass=true, reason=true
- Confirmed reason headers are strictly dependent on bypass marker enablement and never emit independently.
- Refactored middleware bypass-header emission into focused helper paths to reduce conditional drift risk while preserving existing behavior.
- Added non-exempt matrix regressions to guarantee bypass/reason headers remain absent across all observability flag combinations.
- Revalidated enforced-path `X-*-RateLimit-Remaining` behavior under each observability flag combination.

### Deferred Redis key-scoping parity update (2026-04-13)

- Added shared deferred Redis key-scoping helper used by both auth and global limiter deferred stores.
- Deferred stores now normalize configured Redis key prefixes and apply deterministic namespaced key shaping (`<prefix>|<base64url(rawKey)>`) before evaluating fallback in-memory windows.
- Added auth/global backend-selection regressions proving same-prefix stores share budgets while different-prefix stores isolate budgets when sharing the same fallback store.
- Added dedicated key-scoping unit tests covering normalization fallback, deterministic output, and delimiter-safe encoding for raw limiter keys.
- Preserved current rollout compatibility: concrete Redis adapter remains deferred, and default in-memory limiter behavior and response contracts are unchanged.
