# Muses3 Auth System — Production Behavior & Future Readiness

> Generated: 2026-04-15  
> Branch: `claude/test-auth-implementation-PuviU`

---

## Table of Contents

1. [How Your Auth System Behaves in Production](#1-how-your-auth-system-behaves-in-production)
2. [The Token Lifecycle](#2-the-token-lifecycle-what-users-experience)
3. [How You Know the Behavior Is Correct](#3-how-you-know-the-behavior-is-correct)
4. [Production Checklist](#4-production-checklist-what-needs-to-change-from-dev-defaults)
5. [How It Behaves With Future Features](#5-how-it-behaves-with-future-features)
6. [The One Behavioral Risk to Know](#6-the-one-behavioral-risk-to-know)

---

## 1. How Your Auth System Behaves in Production

### The Core Request Lifecycle

Every request to a protected route goes through this middleware chain:

```
Request
  → CORS
  → JWTAccessTokenAuthMiddleware   ← validates bearer token, sets authenticatedActor
  → SessionTokenAuthMiddleware     ← fallback (for non-JWT paths)
  → AuthGuardMiddleware            ← blocks anything not authenticated (401)
  → Your route handler
```

**What this means concretely:**

- A request without a valid JWT gets a `401` before it ever touches your business logic
- A request with an expired JWT (past 15 min) gets a `401` — the iOS client then hits `/auth/refresh`
- A request with a tampered JWT (bad signature) gets a `401`
- The user's `sub` (user ID) and `sid` (session ID) from the JWT are available to every handler via `request.authenticatedActor`

### Route Protection Map

| Route Group | Auth Required | Notes |
|---|---|---|
| `POST /auth/login` | No | Issues JWT + refresh token |
| `POST /auth/refresh` | No | Rotates refresh token, issues new JWT |
| `POST /auth/signup/*` | No | Multi-step signup state machine |
| `POST /auth/verify` | No | OTP verification |
| `GET /auth/sessions` | Yes | Lists active sessions |
| `POST /auth/sessions/revoke` | Yes | Revokes specific session |
| `POST /auth/sessions/revoke-others` | Yes | Revokes all except current |
| `POST /auth/sessions/revoke-all` | Yes | Full session wipe |
| `POST /auth/logout` | Yes | Revokes current session + refresh family |
| `authenticated/*` (all other routes) | Yes | Operations, compliance, etc. |

### Session Metadata Captured Per Session

```
device_name              — User-provided device label
client_platform          — ios / android / web
client_version           — App version string
last_ip_hash             — Hashed IP (not raw — privacy safe)
last_user_agent_hash     — Hashed UA (not raw — privacy safe)
last_seen_at             — Activity timestamp for idle enforcement
created_at               — Session birth (for absolute lifetime enforcement)
```

---

## 2. The Token Lifecycle (What Users Experience)

```
Login
  → Access Token (JWT, 15 min TTL)
  + Refresh Token (opaque, hashed, 7-day idle / 30-day absolute)
        ↓
    Every API call attaches: Authorization: Bearer <access_token>
        ↓
    Token expires → iOS client calls POST /auth/refresh
        ↓
    New access token + NEW refresh token issued
    Old refresh token invalidated (rotation)
        ↓
    If stolen refresh token replayed →
    ENTIRE token family revoked → forced logout on all devices
```

### iOS Client Behavior (`VaporAPIClient+PrivatePipeline.swift`)

The client handles auth failures automatically:

| Server Response | Client Action |
|---|---|
| `200–299` | Success, pass response through |
| `401 / 403` | `handleAuthorizationFailure(reason)` → clear Keychain → navigate to login |
| `400 / 404 / 409 / 422` | `APIClientError.invalidInput` |
| `429` | `APIClientError.invalidInput` (rate limited) |
| `500+` | `APIClientError.server` |

A **single-flight gate** prevents concurrent 401s from racing each other — only one forced-signout fires even if multiple requests fail simultaneously.

### App Launch Bootstrap (`SessionBootstrapService.swift`)

1. Reads token + session snapshot from Keychain
2. Validates snapshot is not expired before hydrating runtime state
3. Clears stale tokens on any bootstrap failure
4. Emits telemetry for restore vs. forced-signout events

---

## 3. How You Know the Behavior Is Correct

### Test Suite — 34+ SOC2-Focused Test Files

Located at: `server/Tests/MusesServerTests/SOC2/`

Run with: `swift test` from `/server/`

| Test Category | File(s) | What's Verified |
|---|---|---|
| **JWT Core** | `JWTManagerTests.swift`, `JWTClaimValidationTests.swift`, `JWTHeaderValidationTests.swift` | Token issuance, signature verification, expiration, clock skew |
| **JWT Config** | `JWTConfigurationValidationTests.swift`, `AppConfigAuthTests.swift` | Bad config crashes at boot (not silently at runtime) |
| **JWT Middleware** | `JWTAccessTokenAuthMiddlewareTests.swift`, `JWTAccessTokenScopeMiddlewareTests.swift`, `JWTMiddlewareOrderingTests.swift` | Bearer validation, scope enforcement, middleware chain order |
| **JWT Failure Telemetry** | `JWTAccessTokenFailureTelemetryTests.swift`, `JWTAccessTokenFailureCodeTelemetryTests.swift` | Structured metadata emitted on every auth failure |
| **Refresh Tokens** | `RefreshRotationTests.swift`, `RefreshTokenFamilyStoreTests.swift`, `AuthRefreshTokenBundleContractTests.swift` | Token hashing, family tracking, rotation, reuse/replay detection |
| **Refresh Endpoint** | `AuthRefreshEndpointBehaviorTests.swift`, `AuthRefreshFamilyRouteTests.swift` | Route contract, rotation correctness |
| **Session Lifecycle** | `SessionSecurityServiceTests.swift`, `SessionAuthBundleTests.swift`, `SessionInternalHandleTests.swift` | Session issuance, concurrent limits, revocation |
| **Session Revocation** | `SessionLogoutJWTCoverageTests.swift`, `SessionRevokeOthersJWTCoverageTests.swift` | Logout clears correct sessions, audit trail written |
| **Session Audit** | `SessionAuditServiceTests.swift` | Audit record written for issuance, refresh, revocation |
| **Route Guards** | `AuthGuardMiddlewareTests.swift`, `AuthControllerRouteProtectionTests.swift` | 401 on anonymous, 403 on wrong actor type |
| **Internal Headers** | `AuthenticatedActorMiddlewareTests.swift` | Dev-only bypass disabled in production |
| **Rate Limiting** | `AuthRateLimitMiddlewarePolicyTests.swift`, `AuthRateLimitBackendSelectionTests.swift`, `AuthRateLimitMiddlewareDiagnosticsSnapshotTests.swift` | 429 enforcement, Redis vs. in-memory backend, per-endpoint policies |
| **Auth Policy** | `AuthPolicyTests.swift` | Lifetime math: idle, absolute, clock skew |
| **Login/Signup DTOs** | `LoginResponseDTOJWTPayloadTests.swift`, `AuthJWTPayloadContractRouteTests.swift` | Contract stability, no legacy keys in payload |

### What to Monitor in Production

| Signal | Where |
|---|---|
| Auth failure metadata | `JWT_FAILURE_TELEMETRY_LEVEL=kindAndCode` (default) — structured events on every failure |
| Session activity | `last_seen_at` on session rows — idle timeout enforcement |
| Audit trail | `SessionAuditRecord` table — every issuance, refresh, revocation + reason |
| Config validity | `JWT_STARTUP_VALIDATION_MODE=fail` — bad config fails at boot, never silently |
| Rate limit hits | 429 responses — sign of brute force or misconfigured client |

---

## 4. Production Checklist (What Needs to Change from Dev Defaults)

| Variable | Dev Default | Production Required | Impact if Skipped |
|---|---|---|---|
| `JWT_SIGNING_SECRET` | `"dev-signing-secret-change-me"` | **Strong random secret** | Anyone can forge valid JWTs |
| `JWT_BEARER_FAILURE_MODE` | `passthrough` | `unauthorized` | Expired tokens degrade silently to anonymous instead of 401 |
| `JWT_STARTUP_VALIDATION_MODE` | `fail` | Keep `fail` | Already safe — bad config crashes at boot |
| `AUTH_RATE_LIMIT_ENABLED` | `false` | `true` | Login endpoint has no brute-force protection |
| `AUTH_RATE_LIMIT_BACKEND` | `in_memory` | `redis` (if multi-instance) | Rate limits don't share state across server instances |
| `DATABASE_TLS_ENABLED` | `false` | `true` | Session/token data in plaintext over network |
| `DATABASE_PASSWORD` | `""` | **Real password** | Database accessible without credentials |
| `JWT_PREVIOUS_SIGNING_SECRETS` | not set | Set during key rotation | Clients mid-rotation get 401 on valid tokens |

### JWT Key Rotation Procedure

1. Generate new signing secret
2. Set old key as: `JWT_PREVIOUS_SIGNING_SECRETS=old-kid:old-secret`
3. Set new key as: `JWT_SIGNING_SECRET=new-secret`, `JWT_ACTIVE_KID=new-kid`
4. Deploy — both keys valid during rotation window
5. After all tokens have expired (15 min), remove old key from `JWT_PREVIOUS_SIGNING_SECRETS`

---

## 5. How It Behaves With Future Features

### MFA / Two-Factor Auth
**Effort: Low**

The signup flow is already a step-wise state machine (`SignupStep.swift` + `SignupDraftService.swift`). Insert an MFA step between password verification and JWT issuance. JWT is only issued after all factors pass — no structural changes needed to session or JWT layer.

### OAuth / Social Login (Google, Apple)
**Effort: Low**

The session issuance path (`SessionSecurityService`) is provider-agnostic. Add a new controller alongside `/auth/login` that validates the OAuth token externally, then calls the same session issuance path. The `User` model absorbs provider metadata fields.

### Android / Web Clients
**Effort: Minimal**

JWT auth is platform-agnostic by design. The `client_platform` field on sessions already stores `ios/android/web`. Route contracts are standard REST — no iOS-specific coupling exists.

### Device Trust / Anomaly Detection
**Effort: Near zero**

Session metadata already captures `last_ip_hash` and `last_user_agent_hash` (hashed, not raw — privacy-safe). Plug an anomaly detection service into the session lookup path. The data is already stored and structured.

### Passwordless / Passkeys
**Effort: Medium**

The signup flow can be extended with a passkey registration step. Session issuance is device-agnostic. The JWT's `sid` already correlates sessions to specific devices, which passkey implementations require.

### Feature Authorization (Roles / Permissions / Scopes)
**Effort: Low**

JWT scope validation is already wired (`JWTAccessTokenScopeMiddlewareTests.swift`). Define new scopes, gate routes with scope-checking middleware — the infrastructure is already present and tested.

### Push Notifications / Background Sessions
**Effort: Low**

Sessions track `last_seen_at` and `device_name`. Background token refresh can be added without changing the session or JWT structure. The iOS `AppLifecycleManager.swift` already handles foreground/background transitions.

### Session Revocation on Security Events (Password Reset, Account Compromise)
**Effort: Already done**

`SessionSecurityService.revokeSession()`, `revokeOtherSessions()`, and `revokeAllSessions()` are implemented and tested. Wire them to security event triggers (password change, admin action, suspicious activity detected).

---

## 6. The One Behavioral Risk to Know

### `JWT_BEARER_FAILURE_MODE=passthrough` (Dev Default)

In `passthrough` mode, a request with a **corrupted or expired JWT** is treated as **anonymous** — not rejected outright.

**In practice:**
- `AuthGuardMiddleware` still blocks anonymous requests on protected routes → 401
- BUT: any route not guarded by `AuthGuardMiddleware` would see an expired token as an unauthenticated (anonymous) request
- This is intentional for dev flexibility — but a misconfiguration risk in production

**Fix:** Set `JWT_BEARER_FAILURE_MODE=unauthorized` in your production environment.

With `unauthorized` mode: any request carrying a JWT (even an expired or malformed one) that fails validation immediately returns `401` — no silent degradation.

---

## Architecture Summary

```
iOS App (SwiftUI)
  ├── SessionManager.swift          — Runtime session state, Combine-published
  ├── SessionBootstrapService.swift — App launch token restoration
  ├── AuthTokenStore.swift          — Keychain read/write
  └── VaporAPIClient.swift          — Attaches Bearer, handles 401 → forced logout

Vapor Server (Swift)
  ├── Middleware Chain
  │   ├── JWTAccessTokenAuthMiddleware  — Validates JWT, sets authenticatedActor
  │   ├── AuthGuardMiddleware           — Enforces authentication on protected routes
  │   └── AuthRateLimitMiddleware       — Per-endpoint throttling
  ├── Auth Module
  │   ├── AuthController               — Route handlers
  │   ├── AuthService / LoginService   — Credential verification
  │   ├── SessionSecurityService       — Session lifecycle (issue, refresh, revoke)
  │   ├── RefreshTokenFamilyStore      — Hashed refresh token storage
  │   └── JWTManager                   — Token issuance & validation
  └── Database (PostgreSQL)
      ├── users
      ├── sessions                     — With metadata, last_seen_at, platform
      ├── refresh_token_families       — Hashed, with family tracking
      ├── session_audit_records        — Full audit trail
      └── verification_codes           — OTP lifecycle
```

---

*This document reflects the implementation on branch `claude/test-auth-implementation-PuviU` as of 2026-04-15.*
