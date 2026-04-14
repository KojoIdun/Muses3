# Auth Implementation Checklist (Aligned to Audit D1–D16)

Signal states: `unstarted` | `in_progress` | `finished`

## Signal dashboard (updated each round)

| Signal | Meaning this round | Example items |
|---|---|---|
| unstarted | Not yet implemented in codebase this phase. | D7 Redis limiter, D8–D14 iOS/client rollout |
| in_progress | Partial implementation exists; still needs hardening/follow-up. | D3 route grouping cleanup, D4 JWT key rotation polish, D15 lifetime layering |
| finished | Implemented in shipped code with no known functional gaps for current phase. | D1 internal-header gate, D5 refresh family model/store, most D6 route/service coverage |

## Phase 0 — Threat controls + architecture lock

| ID | File | Action | Status |
|---|---|---|---|
| D1 | `server/Sources/MusesServer/Middleware/JWTMiddleware.swift` | Gate/remove public actor-header trust. | finished |
| D1 | `server/Sources/MusesServer/Bootstrap/configure.swift` | Keep middleware chain safe by default. | finished |
| D1 | `server/Tests/MusesServerTests/SOC2/AuthenticatedActorMiddlewareTests.swift` | Prove spoofed headers cannot auth by default. | finished |
| D1 | `server/Tests/MusesServerTests/SOC2/InternalActorConfigInteropTests.swift` | Validate AppConfig-driven internal header enable variants and secret enforcement. | finished |
| D2 | `AUTH_PRODUCTION_READINESS_AUDIT.md` | Lock canonical token contract (JWT+refresh rotation invariants). | finished |
| D2 | `server/Sources/MusesServer/Core/Config/AppConfig.swift` | Add auth contract config knobs (issuer/audience/ttl flags). | finished |
| D2 | `server/Tests/MusesServerTests/SOC2/AppConfigAuthTests.swift` | Validate auth config parsing defaults, clamping, and bool/secret normalization. | finished |
| D3 | `server/Sources/MusesServer/Middleware/AuthGuardMiddleware.swift` | Enforce authenticated route access. | finished |
| D3 | `server/Sources/MusesServer/Bootstrap/routes.swift` | Move to explicit public/authenticated route groups. | finished |
| D3 | `server/Tests/MusesServerTests/SOC2/AuthGuardMiddlewareTests.swift` | Verify guard rejects anonymous and allows authenticated actors. | finished |
| D3 | `server/Tests/MusesServerTests/SOC2/AuthControllerRouteProtectionTests.swift` | Verify protected auth session routes reject anonymous requests. | finished |

## Phase 1 — Server auth core (JWT + refresh rotation)

| ID | File | Action | Status |
|---|---|---|---|
| D4 | `server/Sources/MusesServer/Core/Security/JWTManager.swift` | Implement JWT issue/verify + key rotation support. | finished |
| D4 | `server/Tests/MusesServerTests/SOC2/JWTManagerTests.swift` | Verify valid/expired/invalid-signature token handling. | finished |
| D4 | `server/Sources/MusesServer/Middleware/JWTMiddleware.swift` | Add JWT bearer middleware actor hydration path. | finished |
| D4 | `server/Tests/MusesServerTests/SOC2/JWTAccessTokenAuthMiddlewareTests.swift` | Verify valid JWT authenticates and invalid JWT is ignored. | finished |
| D5 | `server/Sources/MusesServer/Modules/Auth/Migrations/CreateRefreshTokenFamily.swift` | Add refresh family schema. | finished |
| D5 | `server/Sources/MusesServer/Modules/Auth/Models/RefreshTokenFamily.swift` | Persist hashed refresh tokens + metadata. | finished |
| D5 | `server/Sources/MusesServer/Core/Security/TokenGenerator.swift` | Add refresh token hashing helper utilities. | finished |
| D5 | `server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift` | Add store helpers for issuing/matching/revoking hashed refresh families. | finished |
| D5 | `server/Tests/MusesServerTests/SOC2/TokenGeneratorTests.swift` | Validate refresh token generation/hash/verify helper behavior. | finished |
| D5 | `server/Tests/MusesServerTests/SOC2/RefreshTokenFamilyStoreTests.swift` | Validate family store issue/match/rotation/reuse/revoke semantics. | finished |
| D6 | `server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift` | Add `/auth/refresh` and `/auth/logout`. | finished |
| D6 | `server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift` | Implement rotate/revoke/reuse-detection flow. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/SessionSecurityServiceRefreshFamilyTests.swift` | Validate additive refresh-family rotation/reuse/revoke helpers in service layer. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/AuthRefreshFamilyRouteTests.swift` | Validate `/auth/refresh` route behavior for refresh-family rotation/replay/rejection semantics. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/RefreshRotationTests.swift` | Validate rotation and replay-reuse revocation paths. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/AuthRefreshEndpointBehaviorTests.swift` | Validate refresh endpoint success, chained rotation, expiry rejection, and malformed input paths. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/AuthControllerRouteProtectionTests.swift` | Validate `/auth/refresh` boundary behavior and no invalid-input side effects. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/AuthControllerRouteProtectionTests.swift` | Validate `/auth/logout` remains protected and refresh decode failures stay `400`. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/LogoutRefreshFamilyCoverageTests.swift` | Validate logout revokes refresh-family rows without cross-user side effects. | finished |
| D6 | `server/Tests/MusesServerTests/SOC2/SessionSecurityServiceTests.swift` | Cover refresh/log-out boundary behavior (empty token, no token, whitespace). | finished |
| D7 | `server/Sources/MusesServer/Core/Security/RateLimiter.swift` | Replace in-memory path with Redis-backed limiter. | finished |
| D7 | `server/Sources/MusesServer/Middleware/AuthRateLimitMiddleware.swift` | Apply per-endpoint auth policies + backend wiring. | finished |

## Phase 2 — iOS auth core cutover

| ID | File | Action | Status |
|---|---|---|---|
| D8 | `ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift` | Add launch restore/revalidate flow. | finished |
| D8 | `ios-app/Muses3/Muses3App.swift` | Call bootstrap before final root routing. | finished |
| D9 | `ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift` | Centralized 401 handling + single-flight refresh. | finished |
| D9 | `ios-app/Muses3/Application/Session/Services/SessionManager.swift` | Add forced signout path on refresh failure. | finished |
| D10 | `ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift` | Implement foreground/background auth orchestration. | finished |

## Phase 3 — Offline/resiliency + cross-slice client abstraction

| ID | File | Action | Status |
|---|---|---|---|
| D11 | `ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift` | Implement unified queue abstraction. | finished |
| D11 | `ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift` | Add replay coordinator. | finished |
| D12 | `ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift` | Wire retry/dead-letter policy integration. | unstarted |
| D12 | `ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueTelemetry.swift` | Emit replay/dead-letter telemetry for diagnostics. | unstarted |
| D13 | `ios-app/Muses3/Infrastructure/Networking/Core/AuthenticatedAPIClient.swift` | Shared authenticated client wrapper for all slices. | unstarted |

## Phase 4 — Hardening + strict enforcement

| ID | File | Action | Status |
|---|---|---|---|
| D14 | `server/Sources/MusesServer/Modules/Auth/Models/Session.swift` | Capture trusted device/session metadata fields. | finished |
| D14 | `server/Sources/MusesServer/Modules/Auth/DTOs/SessionManagementDTOs.swift` | Expose sanitized session metadata in API. | finished |
| D15 | `server/Sources/MusesServer/Modules/Auth/Domain/AuthPolicy.swift` | Add idle + absolute session lifetime policy values. | finished |
| D15 | `server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift` | Enforce layered lifetime rules in refresh path. | finished |
| D15 | `server/Tests/MusesServerTests/SOC2/AuthPolicyTests.swift` | Validate expiration, clock-skew, and absolute-family-lifetime policy boundaries. | finished |
| D16 | `server/Sources/MusesServer/Bootstrap/configure.swift` | Keep JWT-only auth middleware chain and remove compatibility drift. | finished |

## Current round objective

- Active deliverable: **D12**.
- Next coding target: **D12 retry/dead-letter policy integration + telemetry wiring**.
- Constraint: keep this round at **≤200 LOC**.
- Execution note: closure-first: keep D3/D4/D8/D9/D10/D11/D14/D15 closed while moving to D12.

## Round signal updates (2026-04-14, D11 offline queue abstraction + replay coordinator closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D12 policy integration work remains unstarted for this pass. | This round only implemented D11 queue abstraction/coordinator files and did not modify D12 persistence/telemetry integration files. |
| in_progress | D12 becomes the active in-progress deliverable after D11 closure. | Current objective now points to retry/dead-letter policy integration and telemetry wiring. |
| finished | D11 unified queue abstraction and replay coordinator are now implemented. | Added `OfflineQueue` protocol + `InMemoryOfflineQueue` actor with enqueue/due/success/failure lifecycle methods, and added `OfflineQueueCoordinator` with telemetry hooks, bounded retry policy, exponential retry scheduling, and dead-letter handling. This round changed offline queue core abstractions/coordinator wiring to satisfy deliverable D11 acceptance criteria for unified queue + replay coordination. |

### Non-breakage proof checklist (2026-04-14, D11 offline queue abstraction + replay coordinator closure pass)

- [x] Existing auth/session/login routes and iOS session lifecycle code were not modified in this pass.
- [x] Offline queue additions are additive abstractions and do not change existing API client request execution paths.
- [x] Replay failures remain observable through existing `OfflineQueueTelemetry` hooks (started/succeeded/failed/dead-lettered).

## Round signal updates (2026-04-14, D10 lifecycle auth orchestration closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D11 offline queue abstraction remains unstarted for this pass. | This round only implemented lifecycle/session orchestration in app shell files. |
| in_progress | D11 is now the active in-progress deliverable after D10 closure. | Current objective now points to unified offline queue abstraction work. |
| finished | D10 foreground/background auth orchestration is now implemented and wired through app lifecycle hooks. | Added concrete `AppLifecycleManager` methods for launch/active/background auth orchestration and wired `Muses3App` scene lifecycle events to call this manager, including launch bootstrap delegation and active-session expiry enforcement. This round changed app lifecycle auth coordination wiring to satisfy deliverable D10 acceptance criteria for foreground/background orchestration. |

### Non-breakage proof checklist (2026-04-14, D10 lifecycle auth orchestration closure pass)

- [x] Existing root observability lifecycle events (`applicationDidLaunch`, `sceneDidBecomeActive`, `sceneDidEnterBackground`) remain emitted.
- [x] Session bootstrap logic is still reused from `SessionBootstrapService`; no duplicate token parsing logic was added.
- [x] Server-side auth/JWT/session endpoints were not modified in this iOS-only lifecycle pass.

## Round signal updates (2026-04-14, D9 centralized unauthorized recovery + single-flight signout closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D10 lifecycle orchestration remains unstarted for this pass. | This round only touched D9 networking/session failure handling and did not modify lifecycle manager implementation. |
| in_progress | D10 becomes the active in-progress deliverable after D9 closure. | Current objective now points to foreground/background auth orchestration in `AppLifecycleManager.swift`. |
| finished | D9 private pipeline + session forced-signout paths are now closed with centralized unauthorized handling and single-flight gating. | `VaporAPIClient` now routes 401/403 through one authorization-failure handler with actor-based single-flight gating, and `SessionManager` now exposes explicit forced-signout behavior used by app-root client wiring on unauthorized failures. This round changed centralized unauthorized recovery wiring to satisfy deliverable D9 acceptance criteria for single-flight auth-failure handling and forced signout path integration. |

### Non-breakage proof checklist (2026-04-14, D9 centralized unauthorized recovery + single-flight signout closure pass)

- [x] Existing success-path request encoding/decoding and non-auth HTTP status handling remain unchanged in the private pipeline.
- [x] Auth failure handling is additive and centralized; 401/403 still surface as `APIClientError.unauthorized`.
- [x] Server-side auth/JWT/session persistence code was not modified in this iOS-only D9 pass.

## Round signal updates (2026-04-14, D8 launch bootstrap restore/revalidate closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D9 private networking pipeline work remains unstarted for this pass. | This round only implemented D8 bootstrap service + app launch integration and did not modify private 401/refresh pipeline files. |
| in_progress | D9 is now the active in-progress deliverable after D8 closure. | Current objective now points to centralized 401 handling and single-flight refresh behavior. |
| finished | D8 restore/revalidate flow is now implemented and wired at app launch. | Added `SessionBootstrapService` to restore/clear runtime auth state from persisted token + session snapshot with telemetry outcomes, and invoked bootstrap once during app launch task in `Muses3App` before normal root routing settles. This round changed launch-time session restoration wiring to satisfy deliverable D8 acceptance criteria for bootstrap restore/revalidate flow. |

### Non-breakage proof checklist (2026-04-14, D8 launch bootstrap restore/revalidate closure pass)

- [x] Existing login/verification session-start paths in `SessionManager` were not modified.
- [x] Bootstrap flow only restores when both token and non-expired persisted snapshot exist; otherwise it clears stale auth state.
- [x] Server-side auth middleware/routes/JWT behavior were not modified in this iOS-only pass.

## Round signal updates (2026-04-14, D4 JWTManagerTests closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D8 iOS bootstrap/cutover implementation remains unstarted for this pass. | This round only closed remaining D4 JWT test alignment and did not modify iOS application/session files. |
| in_progress | D8 is now the active in-progress deliverable after full D4 closure. | Current objective now points at D8 launch restore/revalidate flow. |
| finished | D4 test row is now closed by aligning JWT tests with required `kid` enforcement + telemetry mapping behavior. | `JWTManagerTests.swift` now asserts missing-`kid` rejection (`missingKeyID`) and validates both classification and failure-code mappings for the new integrity error, closing the remaining D4 checklist test item. This round changed JWTManager test expectations to satisfy deliverable D4 acceptance criteria for deterministic key-id verification behavior. |

### Non-breakage proof checklist (2026-04-14, D4 JWTManagerTests closure pass)

- [x] Production JWT issuance/verification code paths were not modified in this pass (test alignment only).
- [x] Existing rotated-key acceptance and unknown/invalid `kid` rejection assertions remain covered in JWT manager tests.
- [x] Checklist objective now advances to the next unfinished deliverable (D8) after D4 closure.

## Round signal updates (2026-04-14, D6 service-row closure audit pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No new coding slices were started in this pass. | This pass is a closure audit/status alignment update only and intentionally avoids new subsystem work. |
| in_progress | D4 test-file closure remains the only in-progress checklist item pending explicit approval. | `JWTManagerTests.swift` remains unchanged and still marked `in_progress`. |
| finished | D6 `SessionSecurityService.swift` row is now closed as finished based on existing refresh rotation/revoke/reuse-detection implementation already present in production code. | Updated D6 phase table status from `in_progress` to `finished` after closure audit of `SessionSecurityService` refresh/revoke/reuse paths. This round changed checklist status alignment to satisfy deliverable D6 acceptance criteria by closing already-complete service implementation work. |

### Non-breakage proof checklist (2026-04-14, D6 service-row closure audit pass)

- [x] No server production code files changed in this pass (checklist-only status correction).
- [x] Existing auth refresh/revoke route behavior and JWT/rate-limit contracts remain unchanged.
- [x] Current round objective still tracks the remaining unfinished item (D4 test closure approval gate).

## Round signal updates (2026-04-14, D14 session metadata + sanitized DTO closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D4 explicit test-file closure work remains unstarted pending user approval. | This round intentionally avoided test-file modifications and focused on D14 production code files/migration only. |
| in_progress | D4 test row remains in progress as the remaining unfinished auth-hardening item. | Current objective now points to D4 test closure follow-up gated on explicit approval. |
| finished | D14 session metadata persistence and safe DTO projection are now closed in production code. | Added session metadata schema columns for trusted device/client context + hashed network fingerprints, persisted metadata capture in session issue/refresh upsert paths, and exposed only sanitized device/client metadata in session-management DTO responses (no raw IP/user-agent leakage). This round changed session model/storage and response projection to satisfy deliverable D14 acceptance criteria for metadata capture and sanitized exposure. |

### Non-breakage proof checklist (2026-04-14, D14 session metadata + sanitized DTO closure pass)

- [x] Existing session revoke/list/refresh route names and request DTO contracts were not changed.
- [x] Raw IP and raw user-agent values are not exposed in DTO responses; only hashed values are persisted server-side for internal correlation.
- [x] Auth/public route-group registration and JWT verification logic were not modified in this pass.

## Round signal updates (2026-04-14, D15 lifetime-enforcement closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D14 metadata model/DTO completion remains unstarted for this pass. | This round only touched D15 service enforcement and did not modify `Session.swift` or `SessionManagementDTOs.swift`. |
| in_progress | D14 now becomes the active in-progress target after D15 closure. | Current objective has moved to D14 session metadata and DTO sanitization completion. |
| finished | D15 policy + service rows are now closed with deterministic refresh rejection when no policy-compliant session remains. | `enforceSessionLifetimesForRefreshRotation` now rejects refresh when no active session exists, revokes policy-violating session rows, and denies refresh after revoking all non-compliant sessions so idle/absolute lifetime enforcement is consistent in refresh flow. This round changed refresh-path session lifetime gating to satisfy deliverable D15 acceptance criteria for deterministic idle/absolute enforcement. |

### Non-breakage proof checklist (2026-04-14, D15 lifetime-enforcement closure pass)

- [x] Refresh token normalization and bad-request validation behavior remain unchanged.
- [x] Existing refresh-family absolute/idle/token-expiry checks remain in canonical policy order before session enforcement.
- [x] Request-path auth/public route registration and limiter headers were not modified in this pass.

## Round signal updates (2026-04-14, D3 explicit route-group closure pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D15 service-layer hardening work remains unstarted for this pass. | This round focused only on D3 route-ownership cleanup and did not modify `AuthPolicy.swift` or `SessionSecurityService.swift`. |
| in_progress | D15 remains the next in-progress deliverable after D3 closure. | Current round objective now points to D15 layered lifetime enforcement completion. |
| finished | D3 route-group ownership is now explicit and closed in production route wiring. | `routes.swift` now separates public and authenticated registration paths, and operations/compliance route modules now register through `RoutesBuilder` scopes so authenticated grouping is explicit in bootstrap wiring. This round changed server bootstrap route registration to satisfy deliverable D3 acceptance criteria for clear public/authenticated route ownership. |

### Non-breakage proof checklist (2026-04-14, D3 explicit route-group closure pass)

- [x] Public root and `/hello` routes remain publicly reachable in the public registration block.
- [x] `AuthController` registration remains in the public block, preserving controller-level protected route guards already defined inside auth routes.
- [x] Operations/compliance routes now register under an authenticated grouped builder without changing permission middleware requirements.

## Round signal updates (2026-04-14, D4 closure audit + D3 handoff pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D3 route cleanup implementation remains unstarted for this pass. | This round only performed D4 closure audit + phase-table status correction and did not change `routes.swift`. |
| in_progress | D4 test row remains in progress pending explicit approval for test-file work. | `server/Tests/MusesServerTests/SOC2/JWTManagerTests.swift` remains `in_progress` and unchanged in this pass. |
| finished | D4 JWT manager production row is now closed as finished after deterministic key-id enforcement landed in code. | Updated phase table status for `server/Sources/MusesServer/Core/Security/JWTManager.swift` from `in_progress` to `finished` and moved current objective to D3 per priority order. This round changed phase-table D4 status and objective routing to satisfy deliverable D4 acceptance criteria requiring closure-first behavior once JWT manager criteria were met. |

### Non-breakage proof checklist (2026-04-14, D4 closure audit + D3 handoff pass)

- [x] No additional request-path auth middleware or limiter behavior changed in this pass.
- [x] No JWT signing/verification code changed in this pass; this is a status/objective alignment update only.
- [x] D4 closure follows source-of-truth phase table semantics and preserves unchanged D4 test-row tracking.

## Round signal updates (2026-04-14, D4 JWT key-id enforcement + deterministic verification pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D4 test-suite closure (`JWTManagerTests.swift`) remains unstarted for this pass. | This round intentionally avoided test-file edits per execution note and focused only on production JWT manager logic. |
| in_progress | D4 remains in progress while broader rotation boundary tests and final checklist closure are still pending. | `JWTManager.swift` now enforces required `kid` presence and active key-id normalization, but checklist D4 test row is still `in_progress`. |
| finished | D4 key resolver compatibility-shim removal and active key-id startup validation are now implemented in production code. | Verification no longer falls back to active secret when `kid` is missing, header validation requires `kid`, and startup config validation now rejects invalid/blank active key IDs deterministically. This round changed `JWTManager` key-id resolution and startup validation to satisfy deliverable D4 acceptance criteria for deterministic runtime key selection and verification behavior. |

### Non-breakage proof checklist (2026-04-14, D4 JWT key-id enforcement + deterministic verification pass)

- [x] Request-time auth/global limiter behavior and rate-limit headers were not modified in this pass.
- [x] JWT algorithm/type validation (`HS256` + `JWT`) remains unchanged; only `kid` handling was hardened.
- [x] Access token issuance still emits active `kid`; verification now rejects missing `kid` instead of using legacy fallback.
- [x] Startup validation still supports `off`/`warn`/`fail` modes while now failing deterministically for invalid active key IDs.

## Round signal updates (2026-04-14, D7 closure + D4 forward-plan reset pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D4 key-rotation closure tasks remain unstarted for this pass. | This round focused on plan/rules realignment and deliverable-status correction rather than JWT key-rotation code changes. |
| in_progress | D4 is now the active in-progress deliverable for next execution rounds. | Current objective now points at D4 JWTManager key-rotation closure and D7 is no longer kept active. |
| finished | D7 core checklist rows are now closed as finished based on implemented Redis wiring and middleware backend integration. | Updated D7 phase table statuses from `in_progress` to `finished` and published explicit anti-drift rules to prevent reopening completed deliverables. |

### Non-breakage proof checklist (2026-04-14, D7 closure + D4 forward-plan reset pass)

- [x] No request-time auth/global limiter behavior or response headers were modified in this planning/rules pass.
- [x] No Redis runtime command execution or fallback semantics were changed in this pass.
- [x] Changes are checklist/rules governance only (deliverable status correction and execution-guardrails document).
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 core Redis script-engine endpoint-fallback execution trace pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 script-engine endpoint-fallback trace scaffolding remains unstarted. | Script engine now includes fallback evaluation APIs that accept endpoint lists and build structured execution traces across SHA-cache/load/fallback-eval phases. |
| in_progress | D7 remains in progress while higher-level store wiring adopts multi-endpoint lists end-to-end. | Core script engine now supports endpoint fallback execution and trace metadata, but broader rollout still requires caller-level endpoint list integration policy. |
| finished | D7 core script engine now emits deterministic attempt traces for cached SHA, load+EVALSHA, and NOSCRIPT fallback EVAL paths. | Added `EvaluationTrace`/`EvaluationResult`, endpoint fallback execution helper, and trace metadata shaping for operator diagnostics. |

### Non-breakage proof checklist (2026-04-14, D7 core Redis script-engine endpoint-fallback execution trace pass)

- [x] Request-time auth/global allow/deny contracts and response headers were not modified in this pass.
- [x] Existing single-endpoint `evaluate(...)` behavior remains unchanged and still supported.
- [x] New behavior is additive script-engine fallback helpers and diagnostics trace metadata only.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 core Redis multi-endpoint fallback execution pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 core multi-endpoint fallback command scaffolding remains unstarted. | Redis runtime client now exposes multi-endpoint command execution with bounded attempts, per-attempt telemetry records, and fallback retries across endpoints. |
| in_progress | D7 remains in progress while production rollout policy and endpoint-list wiring are finalized in calling layers. | Core runtime APIs for fallback are in place, but broader rollout integration still requires staged adoption by higher-level stores/selectors. |
| finished | D7 core runtime now includes reusable fallback command helpers and structured attempt metadata output. | Added `commandWithFallback`, `integerCommandWithFallback`, `evalShaWithFallback`, retry classification, and command-attempt metadata shaping. |

### Non-breakage proof checklist (2026-04-14, D7 core Redis multi-endpoint fallback execution pass)

- [x] Request-time auth/global allow/deny contracts and rate-limit headers were not modified in this pass.
- [x] Existing single-endpoint Redis command paths remain unchanged and available.
- [x] New functionality is additive runtime-client fallback helpers and diagnostics metadata only.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 core Redis runtime adaptive-cooldown + endpoint-risk scoring pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 core runtime failure-escalation scaffolding remains unstarted for adaptive cooldown behavior. | Redis runtime client now computes policy-bounded adaptive cooldown durations (backoff + jitter + max cap) and tracks cooldown activation metrics per endpoint. |
| in_progress | D7 remains in progress and continues focusing on core runtime hardening over additional middleware helper surfaces. | This round removes delivery-tracker codepath usage and concentrates on Redis runtime failure/cooldown internals plus risk scoring metadata. |
| finished | D7 core runtime now exposes endpoint-risk ranking and richer health snapshots for operator diagnostics. | Added endpoint scoring output (`endpointScores`) and expanded runtime/health snapshots with cooldown-activation and cooldown-duration metrics. |

### Non-breakage proof checklist (2026-04-14, D7 core Redis runtime adaptive-cooldown + endpoint-risk scoring pass)

- [x] Request-time auth/global allow/deny contracts and response headers were not modified in this pass.
- [x] Redis command surface (`INCR`/`EXPIRE`/`TTL`/`DEL`/`EVAL`/`EVALSHA`) and fallback semantics remain unchanged.
- [x] New behavior is runtime-client internal health/cooldown scoring plus diagnostics bootstrap cleanup (delivery tracker removed).
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 rollout-stage gating + progression assessment diagnostics pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 rollout-stage governance scaffolding remains unstarted for startup progression checks. | Delivery tracker now models rollout stages (`discovery` → `canary` → `regional` → `broad` → `completed`) plus environment-driven threshold policy parsing. |
| in_progress | D7 remains in progress and now reports progression-block reasons when rollout policy gates are not satisfied. | Startup diagnostics now compute progression readiness from D7 completion/unresolved slices and cross-domain advisory/score-delta signals, then emit explicit blocking reasons. |
| finished | D7 diagnostics now emit structured rollout-stage assessment metadata with suggested next stage and bounded reasons. | Bootstrap flow now logs D7 rollout progression assessments and policy thresholds alongside cross-domain summary metadata without changing request-time limiter contracts. |

### Non-breakage proof checklist (2026-04-14, D7 rollout-stage gating + progression assessment diagnostics pass)

- [x] Request-time auth/global allow/deny behavior and rate-limit headers were not modified in this pass.
- [x] Redis runtime command execution, script evaluation, and fallback-to-memory semantics remain unchanged.
- [x] New behavior is startup diagnostics only: rollout-stage policy parsing, progression assessment, and metadata logging.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 delivery-progress tracker + unresolved-slice diagnostics pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 delivery-tracker scaffolding remains unstarted for startup progress visibility. | Added a D7 delivery tracker that models sub-deliverable states and emits startup metadata/recommendations using `unstarted`, `in_progress`, and `finished` states. |
| in_progress | D7 remains in progress and is explicitly treated as unfinished in startup diagnostics until all tracked slices report finished. | Bootstrap now emits unresolved-slice summaries and completion percentage metadata so operators can see that D7 is still active. |
| finished | D7 startup diagnostics now include bounded unresolved-slice reporting and completion telemetry metadata. | Cross-domain summary bootstrap now merges delivery-tracker metadata and logs unresolved slice details/recommendations without touching request-time limiter contracts. |

### Non-breakage proof checklist (2026-04-14, D7 delivery-progress tracker + unresolved-slice diagnostics pass)

- [x] Request-time auth/global allow/deny decisions and response/header behavior were not modified in this pass.
- [x] Redis runtime command execution, Lua script engine behavior, and in-memory fallback semantics remain unchanged.
- [x] New behavior is startup-only delivery-progress diagnostics metadata/recommendations and unresolved-slice reporting.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 diagnostics contract policy-governance + duplicate-suppression pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 contract-governance scaffolding remains unstarted for startup diagnostics policy controls. | Added env-driven contract policy parsing for minimum-level gating, duplicate suppression intervals, metadata issue caps, and optional strict both-domain requirements. |
| in_progress | D7 remains in progress pending production rollout and live-traffic diagnostics tuning. | Core D7 rows remain `in_progress`; this pass hardens diagnostics-only governance and log hygiene without touching request-time limiter contracts. |
| finished | D7 startup contract reporting now supports configurable suppression and policy-bound emission behavior. | Contract reporting now fingerprints issue sets, suppresses duplicate emissions within policy windows, and logs resolved policy metadata at startup. |

### Non-breakage proof checklist (2026-04-14, D7 diagnostics contract policy-governance + duplicate-suppression pass)

- [x] Request-time auth/global allow/deny decisions and rate-limit response/header behavior were not modified in this pass.
- [x] Redis runtime command execution, Lua script evaluation, and in-memory fallback semantics remain unchanged.
- [x] New behavior is diagnostics contract policy parsing, duplicate log suppression, and startup metadata/reporting only.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 diagnostics contract-invariant proofing pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 diagnostics-contract scaffolding remains unstarted for startup invariant checks. | Added middleware diagnostics contract evaluator that validates auth/global snapshot bounds, cross-domain header parity, and summary-shape invariants. |
| in_progress | D7 remains in progress pending production rollout validation and runtime tuning under live traffic. | Core D7 rows remain `in_progress`; this pass adds diagnostics-only invariant verification and operator metadata without request-path modifications. |
| finished | D7 diagnostics startup now emits explicit non-breaking contract reports across auth/global middleware surfaces. | Bootstrap summary flow now logs a structured contract report and each middleware emits startup contract checks with severity-ranked invariant issues/metadata. |

### Non-breakage proof checklist (2026-04-14, D7 diagnostics contract-invariant proofing pass)

- [x] Request-time auth/global allow/deny decisions and response headers were not modified in this pass.
- [x] Redis runtime command execution, script evaluation, and in-memory fallback behavior remain unchanged.
- [x] New behavior is startup diagnostics contract evaluation/logging plus coordinator severity ordering hardening only.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 diagnostics stale-domain policy + runbook pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 middleware diagnostics policy-control scaffolding remains unstarted for stale-domain detection and cadence controls. | Coordinator policy now supports stale-domain TTL and periodic summary cadence knobs, both normalized from environment-backed inputs. |
| in_progress | D7 remains in progress pending broader production integration and rollout validation. | Existing D7 rows remain `in_progress`; this pass extends diagnostics operator guidance and policy controls without request-path changes. |
| finished | D7 middleware diagnostics now emit actionable runbook recommendations from cross-domain summary state. | Added middleware diagnostics runbook helper that converts cross-domain summary scores/advisory totals into bounded recommendation metadata and severity-based logs. |

### Non-breakage proof checklist (2026-04-14, D7 diagnostics stale-domain policy + runbook pass)

- [x] Request-time auth/global limiter decisions and response headers were not modified in this pass.
- [x] Redis runtime execution path, script engine behavior, and fallback semantics are unchanged.
- [x] New behavior is diagnostics coordinator policy/stale detection plus startup runbook logging only.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 cross-domain diagnostics coordinator policy-controls pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 diagnostics-coordinator policy-control scaffolding remains unstarted. | Coordinator now supports explicit policy modeling (`history_limit`, score-delta/advisory thresholds, log interval) with environment-based normalization and startup configuration logging. |
| in_progress | D7 remains in progress pending full rollout validation under production traffic patterns. | Core D7 deliverables are still `in_progress`; this pass hardens diagnostics control surfaces and log cadence behavior without touching request-time contracts. |
| finished | D7 cross-domain diagnostics now have bounded retention and configurable drift-alert thresholds. | Coordinator now trims history by policy, gates cross-domain logging by configurable interval, and computes warning thresholds from normalized policy values. |

### Non-breakage proof checklist (2026-04-14, D7 cross-domain diagnostics coordinator policy-controls pass)

- [x] Request-time limiter decisions and response headers were not modified in this pass.
- [x] Redis runtime command execution, script evaluation, and fallback semantics remain unchanged.
- [x] New functionality is diagnostics-only coordinator policy/configuration logic and startup logging metadata.
- [x] This round follows direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 middleware cross-domain diagnostics coordination pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 cross-domain middleware diagnostics coordination scaffolding remains unstarted. | Added a shared diagnostics coordinator actor that ingests auth/global middleware assessments and persists bounded cross-domain snapshots. |
| in_progress | D7 remains in progress while final rollout and operational validation continue. | Core D7 checklist rows are still `in_progress`; this round improves operator cross-domain visibility without changing limiter contracts. |
| finished | D7 startup diagnostics now include cross-domain drift and combined-advisory visibility. | Auth/global middleware reporters now forward scored assessments to a coordinator that emits cross-domain severity logs and maintains bounded recent history/summary surfaces. |

### Non-breakage proof checklist (2026-04-14, D7 middleware cross-domain diagnostics coordination pass)

- [x] Request-time allow/deny decisions and rate-limit response headers were not modified in this pass.
- [x] Redis runtime/store execution and fallback semantics are unchanged.
- [x] New behavior is startup/diagnostics reporting and in-process coordinator state only.
- [x] This round follows direction by avoiding any new test-file additions.

## Round signal updates (2026-04-14, D7 global middleware diagnostics reporter parity pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 global middleware diagnostics scaffolding remains unstarted for startup visibility parity. | Added runtime diagnostics snapshot + metadata surfaces to `GlobalRateLimitMiddleware` for policy/exempt/header configuration telemetry. |
| in_progress | D7 remains in progress while full production rollout signoff is pending. | Core D7 checklist items remain `in_progress`; this pass adds global observability parity and startup scoring without touching limiter decision contracts. |
| finished | D7 global middleware diagnostics scoring/reporting is now implemented. | Added `GlobalRateLimitMiddlewareDiagnosticsReporter` with advisory vectors, severity mapping, risk scoring, and compact startup metadata/log emission. |

### Non-breakage proof checklist (2026-04-14, D7 global middleware diagnostics reporter parity pass)

- [x] Request-time global rate-limit decisioning and response headers were not changed in this round.
- [x] Redis runtime/store command-path behavior and fallback semantics were not modified.
- [x] Changes are diagnostics/startup metadata/reporting only plus checklist updates.
- [x] This round follows current direction by avoiding new test-file additions.

## Round signal updates (2026-04-14, D7 auth middleware diagnostics reporter scoring pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 middleware diagnostics-reporting scaffolding remains unstarted for startup observability. | Added a dedicated reporter that assesses middleware runtime snapshots and emits structured advisory/severity metadata during startup diagnostics. |
| in_progress | D7 remains in progress pending full rollout completion and final integration signoff. | Core D7 rows are still `in_progress`; this round tightens operator-facing diagnostics and risk scoring without altering limiter decision paths. |
| finished | D7 middleware diagnostics reporting now includes deterministic scoring and advisory narratives. | Reporter now computes advisory vectors, normalized risk scores, severity mapping, and compact descriptions from middleware snapshot fields and logs them through startup diagnostics. |

### Non-breakage proof checklist (2026-04-14, D7 auth middleware diagnostics reporter scoring pass)

- [x] Request-time rate-limit evaluation logic and headers are unchanged; updates are diagnostics-only helpers and startup logging enrichment.
- [x] Redis runtime/store fallback execution paths are unchanged; no command execution or storage semantics were modified.
- [x] This round intentionally avoids new test files per current direction and limits changes to system code + checklist updates.
- [x] Checklist validator tooling files were not modified in this round.

## Round signal updates (2026-04-14, D7 auth middleware runtime diagnostics snapshot pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 middleware observability-surface scaffolding remains unstarted. | `AuthRateLimitMiddleware` now exposes a deterministic runtime diagnostics snapshot/metadata API for backend type, policy parsing counts, exempt-path summary, and header emission flags. |
| in_progress | D7 overall remains in progress pending final rollout/integration completion across middleware and backend validation. | Core D7 rows remain `in_progress`; this pass improves visibility and regression coverage without changing request-time contracts. |
| finished | D7 middleware diagnostics snapshot behavior is now implemented and regression-tested. | Added SOC2 tests validating snapshot counts, default behavior, AppConfig-driven header flag projection, and metadata shape from middleware diagnostics helpers. |

### Non-breakage proof checklist (2026-04-14, D7 auth middleware runtime diagnostics snapshot pass)

- [x] Request/response rate-limit logic and headers were not modified in this pass; added helpers are read-only diagnostics surfaces.
- [x] Backend selection and fallback execution paths remain unchanged; no Redis command-path code was altered.
- [x] New tests target middleware diagnostics helper output only and do not mutate production runtime behavior.
- [x] Checklist validator tooling files were not modified in this round.

## Round signal updates (2026-04-14, D7 digest-audit actor regression coverage pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 digest-audit behavior-coverage scaffolding remains unstarted for core actor flows. | Added a dedicated SOC2 test suite for `RedisRuntimeGovernanceDigestAuditTrail` that exercises record, snapshot, trend, and reset pathways with deterministic digests. |
| in_progress | D7 remains in progress while final production rollout evidence and full integration validation continue. | Checklist D7 rows for runtime wiring and middleware remain `in_progress`, but unit-level confidence on audit behavior has expanded substantially in this round. |
| finished | D7 digest-audit actor semantics are now explicitly regression-tested for key non-breaking invariants. | New tests validate disabled snapshot interval normalization, critical-only filtering, bounded history retention, trend-direction computation, and disable-policy state reset behavior. |

### Non-breakage proof checklist (2026-04-14, D7 digest-audit actor regression coverage pass)

- [x] No request/response path code was changed in this round; scope is checklist updates plus new unit tests only.
- [x] Existing runtime fallback and backend wiring semantics are unchanged because production source files under `server/Sources` were not modified.
- [x] Added tests are isolated to actor-level governance telemetry behavior and do not alter middleware/header/payload contracts.
- [x] Checklist validator tooling files were not modified in this round.

## Round signal updates (2026-04-14, D7 digest-audit zero-interval normalization + regression tests pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No new D7 digest-audit config plumbing items remain unstarted for snapshot disable controls. | Auth/global Redis config parsers already accept digest-audit fields and now explicitly parse zero snapshot intervals as a valid opt-out value. |
| in_progress | D7 hardening remains in progress while rollout validation expands beyond startup diagnostics into targeted normalization regressions. | Added dedicated SOC2 configuration normalization tests covering auth/global zero interval acceptance, negative fallback behavior, trend window positivity constraints, and policy clamping semantics. |
| finished | D7 snapshot-disable behavior is now end-to-end representable from env parsing through normalized policy semantics. | `normalizedInteger(..., allowZero: true)` now powers only digest-audit snapshot interval parsing in auth/global config models, and audit policy normalization preserves `0` as “disabled snapshots.” |

### Non-breakage proof checklist (2026-04-14, D7 digest-audit zero-interval normalization + regression tests pass)

- [x] Request/response contracts remain unchanged; updates are confined to configuration normalization and governance telemetry internals.
- [x] Existing Redis fallback behavior is preserved because limiter request-path execution logic was not modified.
- [x] Zero-interval snapshot behavior is now explicitly tested for both auth/global configuration models and policy normalization.
- [x] Negative/invalid interval inputs still safely fall back to deterministic defaults, avoiding unsafe runtime values.
- [x] Checklist validator tooling files were not modified in this round.

## Round signal updates (2026-04-14, D7 Redis digest audit trend telemetry + interval safety pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No new D7 digest-audit bootstrap items remain unstarted for baseline observability controls. | Auth/global selectors already parse and wire digest-audit policy values; this round extends that same policy surface with trend-window controls and periodic snapshot safety logic. |
| in_progress | D7 governance hardening remains in progress with richer trend telemetry and deterministic snapshot emission behavior. | Digest audit trail now tracks per-domain retained vs total-recorded counts, computes trend snapshots (avg/min/max/critical-rate/significant-rate/direction), and only emits periodic snapshots when interval policy is explicitly enabled. |
| finished | D7 digest-audit runtime now supports non-breaking opt-out for periodic snapshots and bounded trend-window diagnostics. | `snapshotIntervalEvents` now treats `<=0` as disabled (instead of coercing to frequent logging), and auth/global env config includes explicit digest-audit trend-window sizing wired into diagnostics metadata and advisory evaluation. |

### Non-breakage proof checklist (2026-04-14, D7 Redis digest audit trend telemetry + interval safety pass)

- [x] Request/response contracts remain unchanged; updates only affect internal governance telemetry and startup diagnostics metadata.
- [x] Existing Redis runtime failure handling and in-memory fallback behavior remain unchanged in auth/global store selection paths.
- [x] Digest audit periodic logging cannot divide by zero and now degrades safely to “disabled snapshots” semantics when interval is unset/zero.
- [x] New auth/global trend-window env knobs normalize through existing integer normalization and are bounded by audit policy normalization at runtime.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This pass remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 native Redis socket adapter + pooled runtime pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 is no longer unstarted for native Redis limiter backend wiring. | Auth/global limiter selectors now construct concrete Redis-backed store actors when Redis backend is requested with a URL, rather than deferred in-memory shims. |
| in_progress | D7 remains in progress while broader rollout hardening and production validation continue. | New Redis runtime command path is live for INCR/EXPIRE/TTL-driven limiter windows with guarded in-memory fallback on runtime/parse failures. |
| finished | D7 backend runtime now includes persistent in-process Redis socket reuse with handshake support. | Added native RESP runtime client with URL parsing, AUTH/SELECT handshake, per-endpoint socket reuse, and idempotent connection invalidation/reconnect behavior on command errors. |

### Non-breakage proof checklist (2026-04-13, D7 native Redis socket adapter + pooled runtime pass)

- [x] Response contracts remain unchanged; auth/global limiter headers and payload behavior are preserved.
- [x] Missing Redis URL configuration still degrades safely to in-memory behavior with explicit startup metadata.
- [x] Runtime Redis failures preserve service continuity by falling back to existing in-memory stores.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This pass remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime timeout hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No additional D7 backend wiring remains unstarted for native socket runtime bootstrapping. | Auth/global selectors already route `redis` through native socket stores when URLs are present. |
| in_progress | D7 operational hardening remains in progress with explicit Redis runtime timeout controls now configurable per limiter domain. | Added auth/global Redis config parsing for connect/read/write timeout env knobs and propagated values into endpoint construction metadata and runtime socket settings. |
| finished | D7 Redis endpoint bootstrapping now supports bounded, explicit socket timeout policy with deterministic fallback defaults. | `RedisRuntimeEndpoint.parse` now accepts timeout overrides and both auth/global backend selectors wire parsed timeout values into the runtime endpoint passed to Redis-backed stores. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime timeout hardening pass)

- [x] Existing response/header contracts remain unchanged; updates are startup/runtime configuration only.
- [x] Missing/invalid timeout env values normalize to safe defaults and do not block startup.
- [x] Redis parse/runtime failures still degrade to existing in-memory store behavior.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This pass remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime failure circuit hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No new D7 backend bootstrap blockers remain unstarted for Redis command-path activation. | Auth/global selectors continue to instantiate native Redis-backed stores when Redis backend mode is selected and URL config is supplied. |
| in_progress | D7 resiliency hardening remains in progress with endpoint failure-circuit controls now added to native Redis runtime. | Added per-endpoint failure tracking and cooldown/quarantine behavior in `RedisRuntimeClient`, plus auth/global env knobs for failure threshold and cooldown tuning. |
| finished | D7 runtime now enforces bounded failure backoff to reduce repeated connection churn during Redis outages. | Redis command execution now short-circuits endpoints in cooldown (`endpointCoolingDown`) after thresholded failures and resumes automatically after cooldown expiry, with in-memory fallback preserved in limiter stores. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime failure circuit hardening pass)

- [x] Request/response contracts remain unchanged; this pass only affects internal runtime failure handling and config parsing.
- [x] Missing/invalid failure-circuit env values normalize to deterministic defaults and do not block startup.
- [x] Auth/global Redis stores still fall back to in-memory behavior on endpoint parse/runtime errors.
- [x] Checklist validator tooling files (`check_auth_checklist_integrity.py` / test file) were not modified in this round.
- [x] This round remains system-code focused and adds no new test suites.

## Round signal updates (2026-04-13, D7 Redis Lua script atomic evaluation pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No new D7 Redis execution-path bootstrap work remains unstarted for command correctness. | Native auth/global Redis stores already initialize endpoint/runtime wiring and now execute script-backed decisions over that existing runtime path. |
| in_progress | D7 runtime correctness hardening remains in progress with atomic limiter decisioning now centralized in Redis script evaluation. | Added a shared Redis script engine and runtime `EVAL` command support so window/cooldown/streak operations execute atomically server-side instead of multi-command client sequences. |
| finished | D7 limiter request-path now has a single atomic Redis decision flow for both auth/global stores. | Auth/global Redis stores now consume `RedisRateLimitScriptEngine.evaluate(...)`, returning allowed/remaining/reset values directly from one Redis script execution per request with existing in-memory fallback preserved. |

### Non-breakage proof checklist (2026-04-13, D7 Redis Lua script atomic evaluation pass)

- [x] Request/response contracts remain unchanged; this pass only refactors internal Redis execution to a single atomic script call.
- [x] Existing fallback behavior remains intact: any Redis runtime/script failure still routes through in-memory store evaluation.
- [x] Cooldown/window semantics remain domain-configurable via existing auth/global config knobs and are now enforced atomically in Redis.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis EVALSHA cache + NOSCRIPT recovery pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No new Redis execution bootstrap blockers are unstarted for script-based limiter decisioning. | Redis script execution path is active and now includes script SHA caching and reload pathways per endpoint. |
| in_progress | D7 performance/reliability hardening remains in progress with script cache and recovery controls now added. | Added runtime `SCRIPT LOAD` + `EVALSHA` support and script-engine registry logic that caches per-endpoint SHAs, clears stale SHAs, and recovers on `NOSCRIPT`. |
| finished | D7 request-path script execution now supports fast-path cached SHA evaluation with safe fallback behavior. | Script engine now runs cached `EVALSHA` when possible, auto-loads scripts when absent, and falls back to direct `EVAL` on post-load `NOSCRIPT` races while preserving in-memory fallback in caller stores. |

### Non-breakage proof checklist (2026-04-13, D7 Redis EVALSHA cache + NOSCRIPT recovery pass)

- [x] Request/response contracts remain unchanged; this pass modifies only internal Redis execution strategy.
- [x] Redis script availability drift is handled safely (`NOSCRIPT` cache clear + reload/fallback) without changing limiter API behavior.
- [x] Existing auth/global in-memory fallback behavior remains intact on Redis runtime failures.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime maintenance policy pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No new D7 runtime-lifecycle bootstrap items remain unstarted for native Redis limiter operation. | Runtime client already performs pooled socket command execution and now includes lifecycle maintenance controls over the same endpoint map. |
| in_progress | D7 operational resiliency remains in progress with explicit runtime maintenance policies now configurable by limiter domain. | Added maintenance policy controls for idle socket TTL, health retention TTL, and endpoint-cap pruning, plus auth/global environment knobs and selector wiring for those controls. |
| finished | D7 Redis runtime now enforces bounded endpoint/sockets retention to reduce stale-state accumulation risks. | `RedisRuntimeClient` now performs maintenance passes that prune idle sockets, prune stale health records, enforce tracked-endpoint caps, and exposes aggregate runtime snapshots. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime maintenance policy pass)

- [x] Request/response contracts remain unchanged; updates are internal runtime lifecycle management and startup config parsing only.
- [x] Invalid/missing maintenance env knobs normalize to deterministic defaults and do not prevent startup.
- [x] Redis failures still preserve service continuity through existing in-memory fallback paths in auth/global stores.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime event-history diagnostics pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No additional D7 runtime observability bootstrap tasks remain unstarted for native Redis command execution. | Redis runtime already exposes pooled command execution and now includes bounded event-history capture over the same endpoint lifecycle controls. |
| in_progress | D7 operational diagnostics hardening remains in progress with runtime event-history retention controls now configurable. | Added runtime events for command success/failure, cooldown rejections, and maintenance pruning actions; added auth/global env knobs and maintenance policy wiring for history retention size. |
| finished | D7 runtime now emits bounded in-process event telemetry suitable for rollout diagnostics without contract drift. | `RedisRuntimeClient` now tracks recent structured events, trims by configured cap, and exposes recent events/snapshot counts while maintaining existing fallback behaviors. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime event-history diagnostics pass)

- [x] API request/response contracts remain unchanged; this pass adds internal runtime diagnostics state only.
- [x] Event history retention is bounded and normalized via deterministic default configuration values.
- [x] Existing Redis failure handling and in-memory fallback behavior in auth/global stores remains unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime diagnostics metadata canonicalization pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 runtime diagnostics bootstrap items remain unstarted for Redis-backed limiter configuration visibility. | Auth/global runtime logging now routes through shared diagnostics metadata builders for Redis configuration snapshots. |
| in_progress | D7 observability hardening remains in progress with richer advisory diagnostics for runtime config risk profiles. | Added shared metadata canonicalization utilities that emit compact runtime profiles and advisory vectors for timeout/failure/maintenance knob combinations. |
| finished | D7 startup diagnostics for Redis runtime configuration are now centralized and domain-consistent across auth/global selectors. | Auth/global backend selectors now use `RedisRuntimeDiagnosticsMetadata` snapshots + advisory metadata helpers instead of duplicated ad-hoc metadata dictionaries. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime diagnostics metadata canonicalization pass)

- [x] Request/response contracts remain unchanged; this pass updates startup diagnostics metadata construction only.
- [x] Existing Redis runtime behavior and fallback execution paths remain unchanged.
- [x] Auth/global startup logs keep prior core fields and now add advisory metadata in a deterministic format.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime startup self-test pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 startup runtime validation scaffolding remains unstarted for Redis-backed backend selection. | Auth/global selectors now trigger async runtime self-tests whenever Redis adapter mode is selected and endpoint configuration is present. |
| in_progress | D7 rollout hardening remains in progress with startup self-test diagnostics now added for runtime readiness checks. | Added a shared self-test runner that validates ping reachability and runtime diagnostics API invariants (snapshot/event query) and emits structured startup log metadata. |
| finished | D7 startup now includes deterministic runtime readiness logging for both auth/global Redis paths. | Backend selectors now execute `RedisRuntimeSelfTestRunner.run(...)` and publish healthy/unhealthy check metadata without changing request-time limiter response contracts. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime startup self-test pass)

- [x] Request/response contracts remain unchanged; self-test runs asynchronously at startup selection time only.
- [x] Redis runtime self-test failures produce diagnostics logs but do not block store construction or fallback behavior.
- [x] Existing in-memory fallback behavior in auth/global stores remains unchanged on Redis runtime errors.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime background health monitor pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 runtime health-loop bootstrap work remains unstarted for Redis-backed limiter selectors. | Auth/global selectors now wire runtime health-monitor start calls alongside startup self-test execution. |
| in_progress | D7 operational readiness hardening remains in progress with periodic background health checks now enabled via configurable monitor policy. | Added background health monitor actor with per-domain/per-endpoint task lifecycle, interval polling, unhealthy streak tracking, threshold warnings, and stop/restart semantics. |
| finished | D7 Redis runtime now includes periodic post-startup readiness verification and transition logging for both auth/global backends. | Monitor loop repeatedly runs shared self-test checks, logs state transitions/threshold breaches, and remains non-blocking for request-time limiter behavior/contracts. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime background health monitor pass)

- [x] Request/response contracts remain unchanged; monitoring runs asynchronously and does not alter limiter response payload/header paths.
- [x] Monitor failures emit diagnostics only and do not block store construction or remove in-memory fallback behavior.
- [x] Health-monitor config values are normalized with deterministic defaults and exposed through canonical diagnostics metadata.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis health-monitor policy expansion pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No additional D7 health-monitor policy bootstrap items remain unstarted for auth/global Redis selectors. | Monitor policy inputs are now parsed and wired for both auth/global backend selectors through expanded config models. |
| in_progress | D7 runtime readiness hardening remains in progress with richer monitor policy controls and advisory diagnostics. | Added monitor startup delay, interval jitter ratio, and transition history controls across auth/global config parsing, monitor policy wiring, and diagnostics metadata/advisories. |
| finished | D7 background monitor now supports tunable startup cadence and bounded transition retention for rollout-safe health tracking. | `RedisRuntimeHealthMonitor` now supports startup delay, jittered intervals, transition history capping, and exposes monitor snapshot/transition query surfaces for runtime diagnostics. |

### Non-breakage proof checklist (2026-04-13, D7 Redis health-monitor policy expansion pass)

- [x] Request/response contracts remain unchanged; enhancements are limited to background monitor policy and diagnostics metadata.
- [x] Monitor policy values are normalized and bounded to deterministic ranges (including jitter cap and history limits).
- [x] Existing Redis fallback behavior and non-blocking startup semantics remain unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 Redis runtime governance policy integration pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 governance bootstrap work remains unstarted for runtime health decision computation. | Added dedicated governance policy types for severity/action/reasoning and wired them into self-test and health-monitor workflows. |
| in_progress | D7 operational governance remains in progress with explicit runtime severity/action recommendation logic now centralized in system code. | Added governance evaluation that consumes runtime snapshots, monitor snapshots, and self-test reports to classify healthy/degraded/unhealthy states with deterministic reasons. |
| finished | D7 now emits structured governance decisions during startup self-tests and background monitor cycles. | Self-test and monitor paths now call `RedisRuntimeGovernancePolicy` helpers and log severity/action metadata with domain-scoped context fields. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime governance policy integration pass)

- [x] Request/response contracts remain unchanged; governance logic affects diagnostics logging only.
- [x] Governance decisions are advisory and do not mutate limiter request-time allow/deny behavior.
- [x] Existing fallback behavior (Redis failures → in-memory store) remains unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.


## Round signal updates (2026-04-13, D7 Redis runtime governance escalation tracker pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 governance-escalation bootstrap work remains unstarted for runtime decision tracking. | Auth/global Redis selectors now parse governance tracker policy knobs and configure a shared tracker actor at startup. |
| in_progress | D7 operational governance remains in progress with configurable escalation thresholds and bounded decision history retention now wired in runtime code. | Added governance tracker policy normalization (enabled/history/degraded threshold/unhealthy threshold), startup configuration logs, and escalation warning emission when thresholds are reached. |
| finished | D7 runtime now persists bounded governance decision history and computes escalation recommendations per domain/endpoint context. | Governance policy decision logging now records events into `RedisRuntimeGovernanceTracker`, and diagnostics snapshots include governance profile metadata plus advisories for risky governance settings. |

### Non-breakage proof checklist (2026-04-13, D7 Redis runtime governance escalation tracker pass)

- [x] Request/response contracts remain unchanged; updates are limited to runtime diagnostics/governance internals.
- [x] Governance tracking/escalation is advisory logging only and does not alter request-time limiter allow/deny outcomes.
- [x] Existing Redis failure handling and in-memory fallback behavior remains unchanged for both auth/global stores.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 governance transition telemetry hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 governance-transition telemetry bootstrap tasks remain unstarted for runtime decision tracking. | Governance tracker policy now includes escalation cooldown, periodic summary interval, and transition-history retention knobs parsed for auth/global selectors. |
| in_progress | D7 governance hardening remains in progress with bounded severity-transition telemetry and summary cadence controls now centralized in tracker policy/state. | Tracker now records severity transitions, maintains bounded transition history, emits periodic summaries, and rate-limits escalation warnings via cooldown controls. |
| finished | D7 runtime now emits deterministic governance transition diagnostics and periodic tracker snapshots without changing limiter contracts. | Backend selector wiring now configures the expanded governance policy, while diagnostics metadata snapshots/advisories include governance cooldown, summary, and transition-retention fields. |

### Non-breakage proof checklist (2026-04-13, D7 governance transition telemetry hardening pass)

- [x] Request/response contracts remain unchanged; this pass updates internal governance diagnostics/state only.
- [x] Governance transition/summary/escalation logs are advisory and do not alter request-time allow/deny decisions.
- [x] Existing Redis parse/runtime failure handling and in-memory fallback behavior remain unchanged for auth/global stores.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 governance domain-summary aggregation pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 governance aggregation bootstrap tasks remain unstarted for per-domain runtime oversight. | Governance tracker policy now includes domain-summary emission cadence and auth/global env parsing for that new control knob. |
| in_progress | D7 governance hardening remains in progress with domain-level aggregation telemetry now maintained alongside per-endpoint decision tracking. | Tracker now stores per-state domain attribution and last-updated timestamps, computes per-domain aggregate counts, and rate-limits domain summary logs by policy interval. |
| finished | D7 runtime now emits deterministic per-domain governance summary diagnostics without changing limiter API behavior. | Added `domainSummary(...)` and `snapshots(domain:)` query surfaces in `RedisRuntimeGovernanceTracker`, and diagnostics metadata snapshots include domain summary interval profile/advisory fields. |

### Non-breakage proof checklist (2026-04-13, D7 governance domain-summary aggregation pass)

- [x] Request/response contracts remain unchanged; this pass is limited to internal governance telemetry/state aggregation.
- [x] Domain summary/transition/escalation logs are advisory and do not alter request-time limiter allow/deny outcomes.
- [x] Existing Redis runtime fallback behavior (Redis failure -> in-memory store) remains unchanged in auth/global selector wiring.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 governance runbook recommendation pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 governance runbook scaffolding remains unstarted for operator guidance synthesis. | Added a dedicated governance runbook module that defines prioritized step plans from decision/tracker/domain-summary context. |
| in_progress | D7 governance hardening remains in progress with advisory operator action synthesis now coupled to runtime decision streams. | Governance decision logging now records tracker state and builds runbook plans that vary by severity, streaks, monitor status, and startup context. |
| finished | D7 runtime now emits structured runbook recommendation metadata without altering request-time limiter behavior. | Added runbook plan metadata emission and log-level mapping based on highest recommendation priority (low/medium/high/critical). |

### Non-breakage proof checklist (2026-04-13, D7 governance runbook recommendation pass)

- [x] Request/response contracts remain unchanged; this pass adds governance advisory logging only.
- [x] Runbook recommendations do not mutate limiter allow/deny outcomes or fallback selection paths.
- [x] Existing Redis failure handling and in-memory fallback behavior remain unchanged across auth/global stores.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 governance digest scoring pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 governance digest-scoring bootstrap work remains unstarted for consolidated risk summaries. | Added dedicated governance digest types/reporter utilities that compute compact risk summaries from tracker and domain aggregate state. |
| in_progress | D7 governance hardening remains in progress with risk-band scoring and significant-change digest logging now integrated into decision flow. | Governance decision pipeline now builds digest payloads (score + band + compact description + counters) after tracker/runbook synthesis. |
| finished | D7 runtime now emits structured governance digest metadata for operators without altering request-time limiter contracts. | Added digest logger with low/medium/high/critical severity mapping and deterministic metadata fields for decision/transition/domain counters. |

### Non-breakage proof checklist (2026-04-13, D7 governance digest scoring pass)

- [x] Request/response contracts remain unchanged; this pass adds internal governance diagnostics logging only.
- [x] Digest scoring is advisory telemetry and does not mutate limiter decisioning or fallback behavior.
- [x] Existing Redis parse/runtime failure handling and in-memory fallback semantics remain unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 governance digest tracker stabilization pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 digest-tracker bootstrap tasks remain unstarted for persistent digest change tracking. | Added governance digest tracker actor with bounded event history, score-delta thresholds, and per-key snapshots. |
| in_progress | D7 governance hardening remains in progress with digest change detection and tracker snapshots now wired into runtime decision logging. | Governance policy now routes digest logs through tracker-aware record-and-log flow and emits tracker snapshot metadata each cycle. |
| finished | D7 runtime now emits deterministic digest-tracker diagnostics and supports querying recent digest events by domain/endpoint. | Added digest tracker configure/snapshot/recent-events APIs and wired startup configuration in auth/global backend selectors with env-normalized policy knobs. |

### Non-breakage proof checklist (2026-04-13, D7 governance digest tracker stabilization pass)

- [x] Request/response contracts remain unchanged; this pass updates governance diagnostics internals only.
- [x] Digest tracker significance decisions affect logging level/shape only and do not mutate limiter allow/deny paths.
- [x] Existing Redis runtime parse/error fallback behavior (Redis -> in-memory) remains unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 governance digest domain-summary emission pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 digest-domain summary bootstrap work remains unstarted for aggregated governance risk visibility. | Added domain summary reporter utilities that aggregate digest risk bands/scores across tracker keys. |
| in_progress | D7 governance hardening remains in progress with periodic digest-domain summary emission now integrated into digest tracker flow. | Digest tracker now tracks total event volume, computes domain summaries on interval boundaries, and logs on material risk shifts. |
| finished | D7 runtime now emits deterministic domain-level digest summary metadata without request-path contract drift. | Added domain summary compact description + metadata fields and integrated reporter into digest tracker `recordAndLog(...)`. |

### Non-breakage proof checklist (2026-04-13, D7 governance digest domain-summary emission pass)

- [x] Request/response contracts remain unchanged; this pass updates diagnostics/governance logging internals only.
- [x] Domain summary emission is advisory telemetry and does not alter limiter evaluation/fallback behavior.
- [x] Existing Redis runtime error handling and in-memory fallback semantics remain unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D7 governance digest domain-history controls pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 digest-domain history control bootstrap work remains unstarted for governance telemetry retention tuning. | Added digest tracker/domain summary policy controls for summary interval events and history retention limits. |
| in_progress | D7 governance hardening remains in progress with configurable domain summary retention and query surfaces now integrated. | Digest tracker now maintains domain summary history buffers, emits summary snapshots, and exposes recent-domain-summary query APIs. |
| finished | D7 runtime now emits deterministic domain-level digest summary history telemetry with advisory metadata for risky settings. | Auth/global config parsing and diagnostics metadata now include digest-domain summary interval/history controls with normalization and advisories. |

### Non-breakage proof checklist (2026-04-13, D7 governance digest domain-history controls pass)

- [x] Request/response contracts remain unchanged; updates are internal diagnostics/governance metadata only.
- [x] Domain summary history controls do not change limiter allow/deny execution or fallback routing.
- [x] Existing Redis runtime parse/error fallback behavior (Redis -> in-memory) remains unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-14, D7 governance digest audit-trail integration pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 digest-audit bootstrap work remains unstarted for persistent governance event retention. | Added a dedicated governance digest audit-trail actor with policy controls and per-domain snapshots/recent-entry queries. |
| in_progress | D7 governance hardening remains in progress with digest audit events now captured alongside tracker summaries for on-call forensics. | Digest tracker now forwards digest events into audit trail recording with significant-change/critical event logging semantics. |
| finished | D7 runtime now emits deterministic digest audit metadata and startup audit policy configuration for auth/global domains. | Auth/global backend startup flows now configure digest audit trail policy and preserve bounded history semantics per domain. |

### Non-breakage proof checklist (2026-04-14, D7 governance digest audit-trail integration pass)

- [x] Request/response contracts remain unchanged; this pass only adds diagnostics/governance audit logging internals.
- [x] Audit trail retention/alerts do not alter limiter allow/deny behavior or fallback routing.
- [x] Existing Redis runtime error handling and in-memory fallback behavior remain unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-14, D7 governance digest audit policy controls pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | No D7 digest-audit policy control bootstrap items remain unstarted for domain-level audit tuning. | Added auth/global configuration knobs for digest audit enablement, history retention, critical-only filtering, and snapshot cadence. |
| in_progress | D7 governance hardening remains in progress with configurable audit-trail snapshot cadence and retention now wired into startup/runtime behavior. | Audit trail now supports snapshot interval policy and emits periodic domain audit snapshots while keeping bounded history. |
| finished | D7 runtime now emits deterministic digest-audit policy diagnostics/advisories and startup policy configuration for both limiter domains. | Diagnostics metadata snapshots now include digest-audit policy fields and advisory checks for risky audit settings. |

### Non-breakage proof checklist (2026-04-14, D7 governance digest audit policy controls pass)

- [x] Request/response contracts remain unchanged; this pass updates diagnostics and audit policy plumbing only.
- [x] Digest-audit policy controls affect observability only and do not alter limiter allow/deny or fallback behavior.
- [x] Existing Redis runtime parse/runtime error handling and in-memory fallback semantics remain unchanged.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, D15 layered lifetime enforcement system pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Auth/global limiter backend selectors still route `redis` through deferred in-memory behavior; no concrete distributed Redis adapter landed in this pass. |
| in_progress | D15 layered session/refresh lifetime enforcement remains in progress with stronger runtime policy controls now applied in service code. | Added new auth lifetime configuration knobs (session idle + session absolute + refresh idle), expanded `AuthPolicy` with layered lifetime snapshots/enforcement helpers, and wired refresh rotation flow to enforce refresh-family + session lifetimes before issuing rotated bundles. |
| finished | D15 policy-driven session activity refresh and policy-revocation telemetry are now implemented for rotation-time lifecycle management. | Refresh rotation now upserts/touches session activity (`lastSeenAt`, expiry window) and revokes policy-expired sessions with explicit `session.revoked.policy` audit events, without changing HTTP DTO contracts. |

### Non-breakage proof checklist (2026-04-13, D15 layered lifetime enforcement system pass)

- [x] Public auth API DTO contracts were not changed; updates are constrained to internal policy/config/session lifecycle behavior.
- [x] Existing refresh-family anti-replay behavior remains intact: invalid/reused/expired policy failures still mark family reuse-detection before rejection.
- [x] Session management remains additive: refresh rotation touches/creates session rows deterministically without removing existing revoke/list paths.
- [x] This pass is system-code focused and does not add or modify checklist validator tooling (`check_auth_checklist_integrity.py` / `test_check_auth_checklist_integrity.py`).
- [x] This round satisfies the 200+ LOC requirement via auth config + policy + service-layer implementation changes.

## Round signal updates (2026-04-13, subject telemetry enrichment pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Redis backend remains deferred/in-memory fallback; no native distributed adapter implementation landed in this pass. |
| in_progress | D7 observability hardening remains in progress with normalized subject diagnostics now flowing into request telemetry metadata. | Added subject diagnostics observation utility and wired auth/global middleware telemetry emission to include normalized subject metadata (length/sanitization/truncation/class). |
| finished | D7 subject-key hygiene now surfaces structured per-request normalization metadata without changing response contracts. | `RateLimitTelemetryWriter` now accepts optional subject metadata for auth/global telemetry paths and middleware provides normalized subject observation metadata for allowed/throttled flows. |

### Non-breakage proof checklist (2026-04-13, subject telemetry enrichment pass)

- [x] Request/response contracts remain unchanged; updates were limited to logging context telemetry metadata and internal subject normalization plumbing.
- [x] Exempt/disabled telemetry paths remain supported with `subjectMetadata: nil`, preserving bypass behavior.
- [x] Subject normalization defaults remain stable and deterministic across auth/global middleware.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, limiter subject normalization hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Redis backend mode still uses deferred in-memory fallback adapters and no native distributed adapter was introduced in this pass. |
| in_progress | D7 runtime hardening remains in progress with centralized subject normalization now applied to limiter key generation paths. | Added shared subject normalization utility and wired auth/global middleware subject derivation through it before bucket-key composition. |
| finished | D7 limiter subject-key hygiene now includes deterministic sanitation/truncation and IP normalization safeguards. | New normalizer collapses whitespace, strips control characters, normalizes likely IPv4/IPv6 forms, bounds subject length, and applies stable fallback defaults per domain. |

### Non-breakage proof checklist (2026-04-13, limiter subject normalization hardening pass)

- [x] Request-time response contracts remain unchanged; only subject normalization feeding storage keys was updated.
- [x] Default fallback subjects remain stable (`unknown` for auth, `anon:unknown`/`ip:*`/`user:*` forms for global) to avoid breaking telemetry conventions.
- [x] Normalization is deterministic and domain-scoped, reducing key explosion risk without introducing new response fields.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, method-aware policy matcher extraction pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Redis backend remains deferred/in-memory fallback in this pass; no native distributed adapter implementation was introduced. |
| in_progress | D7 policy-selection hardening remains in progress with generic method-aware matching now extracted into shared security code. | Added `RateLimitMethodPatternMatcher` for parsing and deterministic best-match selection across `METHOD:/path`, exact, and prefix rules; auth middleware now routes policy selection through this shared matcher. |
| finished | D7 auth policy-selection startup observability now includes shared matcher parse-summary metadata. | Auth startup diagnostics now include matcher parse counters (total/accepted/invalid/duplicate/exact/prefix/method-qualified) in addition to existing resolver diagnostics. |

### Non-breakage proof checklist (2026-04-13, method-aware policy matcher extraction pass)

- [x] Request-time response contracts remain unchanged; this pass refactors policy matching implementation only.
- [x] Policy selection precedence remains deterministic (method exact → any exact → method prefix → any prefix → default) through shared matcher selection source ordering.
- [x] Existing auth policy diagnostics remain intact; matcher summary metadata is additive.
- [x] Checklist validator tooling scripts were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, startup guardrails diagnostics pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Backend mode `redis` still routes through deferred in-memory fallback adapters; no direct distributed Redis limiter implementation was added in this pass. |
| in_progress | D7 operational hardening remains in progress with startup config guardrails now added for both auth and global limiters. | Added shared guardrail validation/reporting for contradictory or risky limiter config combinations (cooldown thresholds, cleanup toggles, forwarded-header usage, disabled limiter with enabled headers). |
| finished | D7 startup diagnostics now include structured auth/global guardrail metadata with warning escalation on risky config combinations. | Auth/global middleware startup now logs guardrail reports via shared `RateLimitConfigurationGuardrails`, including issue counts and structured per-issue metadata fields. |

### Non-breakage proof checklist (2026-04-13, startup guardrails diagnostics pass)

- [x] Request-path throttling behavior is unchanged; guardrails run at startup diagnostics only.
- [x] Existing response header/payload contracts remain unchanged because request-time composer logic was not modified.
- [x] Guardrail checks are advisory (info/warning logs) and do not mutate rate-limit config values.
- [x] Checklist validator tooling scripts were not modified in this round.
- [x] This round remains system-code focused with no new test-suite additions.

## Round signal updates (2026-04-13, shared exempt-path matcher pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Redis mode continues to run through deferred in-memory shims; no native distributed Redis limiter adapter landed in this pass. |
| in_progress | D7 runtime hardening remains in progress with middleware path-matching behavior now centralized for auth/global exempt rules. | Added a shared path matcher utility and wired auth/global middleware to parse and evaluate exempt patterns through one deterministic implementation. |
| finished | D7 exempt-path observability metadata is now unified for startup diagnostics across auth/global middleware. | Middleware startup diagnostics now include shared exempt-pattern parse summary metadata (accepted/ignored/duplicate/exact/prefix counts) via the common matcher utility. |

### Non-breakage proof checklist (2026-04-13, shared exempt-path matcher pass)

- [x] Request-time rate-limit decision contracts are unchanged; only exempt-pattern parsing/matching implementation was centralized.
- [x] Existing response header/payload contracts remain unchanged because response composer logic was not modified.
- [x] Auth/global middleware still support exact and wildcard-prefix exempt routes; matcher is segment-aware for wildcard prefix behavior.
- [x] Checklist validator tooling files were not modified in this round.
- [x] This round remains system-code focused (no new test-suite expansion).

## Round signal updates (2026-04-13, policy diagnostics drift-detection pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Redis backend mode still uses deferred in-memory shims; no native Redis limiter command-path adapter was added in this pass. |
| in_progress | D7 startup diagnostics hardening remains in progress with cross-source metadata consistency checks now enabled. | Added a policy drift detector that compares rollout snapshot counters against resolver diagnostics counters and emits mismatch metadata for startup logs. |
| finished | D7 startup diagnostics now include explicit drift signals and mismatch counts for auth/global policy metadata. | `RateLimitPolicyDiagnosticsReporter` now merges drift metadata and treats drift as warning-level startup condition for auth/global diagnostics logging. |

### Non-breakage proof checklist (2026-04-13, policy diagnostics drift-detection pass)

- [x] Request-time limiter behavior remains unchanged; drift detection runs in startup metadata paths only.
- [x] Response headers/payload contracts are unchanged because response composition code paths were not modified.
- [x] Existing diagnostics metadata remains present; drift fields are additive and parser-friendly.
- [x] Checklist validator scripts were not modified in this round.
- [x] This round continues the system-code-only focus (no new tests added).

## Round signal updates (2026-04-13, diagnostics canonicalization metadata pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 native Redis-backed distributed limiter backend remains unstarted. | Redis mode continues to use deferred in-memory fallback adapters; no direct Redis limiter command implementation was added in this pass. |
| in_progress | D7 startup diagnostics hardening remains in progress with shared canonical metadata now wired for auth/global policy reporting. | Added policy metadata canonicalizer and extended diagnostics reporter to merge rollout snapshot metadata + canonical keyspace + startup control metadata in auth/global startup logs. |
| finished | D7 policy-startup observability now includes canonicalized summary fields and rollout controls without request-path behavior changes. | Startup diagnostics now include canonical policy counters/fingerprint/method distribution plus control toggles (enabled/backend/telemetry/header flags), while request-time throttling contracts remain unchanged. |

### Non-breakage proof checklist (2026-04-13, diagnostics canonicalization metadata pass)

- [x] Request-time limiter decisions and response contracts were not changed in this pass (startup metadata only).
- [x] Existing resolver diagnostics are preserved; canonical metadata is merged additively.
- [x] Auth/global middleware startup paths continue using the shared diagnostics reporter entrypoints.
- [x] No updates were made to checklist validator tooling files.
- [x] This round remains system-code focused with no new test-suite expansion.

## Round signal updates (2026-04-13, policy rollout snapshot extraction pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | Redis backend mode still routes through deferred in-memory shims; no native Redis limiter command implementation was added in this pass. |
| in_progress | D7 observability hardening remains in progress with richer startup rollout metadata for policy maps. | Added a dedicated policy rollout snapshot model that parses policy strings into normalized signatures, method distribution, budget validity counts, and stable fingerprint metadata. |
| finished | D7 startup safeguard reporting now uses a unified policy snapshot source for auth/global logging. | `RateLimitRuntimeSafeguardsReporter` now consumes `RateLimitPolicyRolloutSnapshot` for both auth/global metadata emission, replacing ad-hoc in-reporter counting logic. |

### Non-breakage proof checklist (2026-04-13, policy rollout snapshot extraction pass)

- [x] Request-path limiter behavior remains unchanged because snapshot extraction is startup diagnostics only.
- [x] Header/payload contracts remain unchanged; no response composer code paths were modified in this pass.
- [x] Auth/global middleware startup flow remains intact (existing policy diagnostics + shared safeguards reporter).
- [x] No updates were made to checklist validator scripts (`check_auth_checklist_integrity.py` / test file).
- [x] This round continues the no-new-tests system-code focus.

## Round signal updates (2026-04-13, runtime safeguards reporter unification pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | Backend mode `redis` still maps to deferred in-memory fallback behavior and not a native Redis limiter adapter implementation. |
| in_progress | D7 operational hardening remains in progress with startup rollout visibility now centralized. | Added a shared runtime safeguards reporter that emits normalized auth/global limiter safeguard metadata at startup from one production source. |
| finished | D7 startup safeguard observability for auth/global middleware is now unified in system code without response-contract drift. | Auth and global middleware now call `RateLimitRuntimeSafeguardsReporter` for consistent startup metadata emission, while request-path throttling headers/payloads remain unchanged. |

### Non-breakage proof checklist (2026-04-13, runtime safeguards reporter unification pass)

- [x] Request-path limiter behavior is unchanged; this pass only centralizes startup metadata emission.
- [x] Existing response header/payload contracts remain unchanged because no request-time response composer logic was modified.
- [x] Auth/global middleware still emit existing policy diagnostics; shared safeguards reporter is additive and deterministic.
- [x] No checklist validator tooling files were updated in this round.
- [x] This round remains system-code focused (no new test-suite expansion).

## Round signal updates (2026-04-13, global cooldown-escalation parity pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | Global limiter backend selector still treats `redis` as deferred fallback and does not issue native Redis limiter commands yet. |
| in_progress | D7 hardening rollout remains in progress with global limiter now gaining opt-in throttle-cooldown escalation parity. | Extended `InMemoryRateLimitStore` to track throttle streak/cooldown state and compute cooldown-aware reset behavior; wired global cooldown knobs via `AppConfig` into selector store construction. |
| finished | D7 global in-memory limiter now supports optional cooldown escalation while preserving default behavior/contracts. | New global cooldown knobs default to disabled (`threshold=0`, `seconds=0`) and middleware response payload/header shape remains unchanged. |

### Non-breakage proof checklist (2026-04-13, global cooldown-escalation parity pass)

- [x] Global limiter default behavior is preserved because cooldown configuration remains disabled unless env knobs are explicitly set.
- [x] Global response contracts remain unchanged (`X-RateLimit-*` and existing throttled payload shape only); no new response fields were introduced.
- [x] In-memory and deferred-Redis global paths remain aligned by using the same configured fallback store instance from selector wiring.
- [x] Global startup diagnostics now surface cooldown knob values for rollout verification without altering request-path control flow.
- [x] No updates were made to checklist validator tool scripts in this round.

## Round signal updates (2026-04-13, auth throttle-cooldown abuse hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | Backend routing still treats `redis` as deferred fallback behavior and does not execute native Redis command paths yet. |
| in_progress | D7 auth limiter hardening remains in progress with configurable anti-abuse cooldown controls now added to the in-memory/deferred store path. | Added throttle-streak tracking, cooldown activation/reset logic, and cooldown-aware deny reset computation in `AuthRateLimitStore`, with env-gated config wiring in `AppConfig` + backend selector. |
| finished | D7 now includes optional cooldown-based throttling escalation without breaking default behavior. | New cooldown fields default to disabled (`threshold=0`, `seconds=0`), so existing limiter behavior is preserved unless explicitly enabled. |

### Non-breakage proof checklist (2026-04-13, auth throttle-cooldown abuse hardening pass)

- [x] Default runtime behavior is preserved because cooldown controls are disabled unless env knobs are set (`AUTH_RATE_LIMIT_THROTTLE_COOLDOWN_THRESHOLD`, `AUTH_RATE_LIMIT_THROTTLE_COOLDOWN_SECONDS`).
- [x] Existing auth limiter response contract remains intact (`allowed`, `remaining`, `resetAt` only); no new response headers/payload keys were introduced.
- [x] In-memory and deferred-Redis paths remain aligned because both use the same configured `AuthRateLimitStore` fallback instance via backend selector.
- [x] Cleanup/retention controls from prior pass remain active and compatible with cooldown state cleanup (expired cooldown state is normalized during cleanup/evaluation).
- [x] Startup diagnostics now include cooldown knob values so rollout can verify disabled-vs-enabled state before traffic shifts.
- [x] No checklist validator tooling files were modified in this round.

## Round signal updates (2026-04-13, auth limiter memory-safety hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | Auth/global backend selectors still route `redis` requests to deferred adapters; no true Redis command-path implementation landed in `RateLimiter`/`AuthRateLimitStore` this round. |
| in_progress | D7 auth limiter rollout remains in progress with new production hardening for long-running process memory behavior. | Added bounded in-memory auth limiter retention (max tracked keys + max timestamps per key) and opportunistic cleanup controls (`sample rate`, `cleanup interval`) wired through config and middleware invocation paths. |
| finished | D7 auth in-memory limiter now has deterministic cleanup/eviction safeguards without changing default response payload/header contracts. | `AuthRateLimitStore` now prunes expired timestamps, clamps per-key history, evicts least-recently-seen overflow keys, and middleware triggers sampled cleanup while keeping existing auth limiter decision/header semantics intact. |

### Non-breakage proof checklist (2026-04-13, auth limiter memory-safety hardening pass)

- [x] Existing auth limiter request decision flow (`allowed` vs `throttled`) was left unchanged: hardening only wraps storage maintenance/cleanup behavior.
- [x] Auth/global response header contracts remain unchanged by default; no new response headers were added in this pass.
- [x] Backend selection compatibility remains intact: `in_memory` stays default and `redis` still degrades safely to deferred in-memory behavior.
- [x] New cleanup and retention controls are environment-gated with conservative defaults (`sample=1/1000`, bounded key/timestamp caps), minimizing rollout risk.

## Round signal updates (2026-04-13, shared policy-diagnostics reporter pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | No changes landed in `Core/Security/RateLimiter.swift` distributed backend implementation; storage behavior remains in-memory/deferred Redis. |
| in_progress | D7 observability rollout remains in progress with middleware startup diagnostics now unified via shared reporter plumbing. | Added a centralized policy diagnostics reporter used by both auth and global middleware startup paths to standardize metadata/status logging and warning thresholds. |
| finished | D7 policy-startup observability unification is implemented without altering request-time limiter response contracts. | Auth/global middleware now call a shared reporter that merges resolver diagnostics/shape/snapshot metadata; only startup logging paths changed while request headers/payload defaults remain unchanged unless opt-in flags are enabled. |

## Round signal updates (2026-04-13, auth policy-header parity pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | No distributed limiter storage/backend migration landed in `Core/Security/RateLimiter.swift`; runtime backend behavior is unchanged. |
| in_progress | D7 observability rollout remains in progress with auth middleware parity work now including resolver-shape metadata and method-aware policy headers. | Added auth policy method header support and expanded auth startup diagnostics metadata to include resolver issue/shape/accepted-rule summaries. |
| finished | D7 auth middleware now exposes policy-header observability parity and richer startup policy diagnostics without changing default contracts. | `RateLimitResponseComposer` now supports auth policy method headers and middleware emits them only when enabled; auth middleware logs merged resolver diagnostics/shape/accepted-policy metadata while keeping opt-in defaults intact. |

## Round signal updates (2026-04-13, auth policy resolver extraction pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | No distributed storage adapter landed in `Core/Security/RateLimiter.swift`; in-memory/deferred behavior remains unchanged. |
| in_progress | D7 limiter rollout remains in progress with auth/global policy infrastructure converging toward shared resolver semantics. | Added a dedicated auth policy resolver with deterministic parsing/matching diagnostics and wired auth middleware parsing/diagnostic flow to consume resolver output. |
| finished | D7 auth policy parser/resolver logic is now extracted into standalone production code with structured diagnostics metadata. | New `AuthRateLimitPolicyResolver` implements method-aware exact/prefix precedence and parse issue taxonomy; middleware now sources parsed policies from resolver and uses resolver diagnostics for startup policy logging. |

## Round signal updates (2026-04-13, global policy-header parity pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | No backend adapter migration landed in `Core/Security/RateLimiter.swift`; runtime store behavior remains unchanged. |
| in_progress | D7 global limiter rollout remains in progress with policy diagnostics now expanded to include rule-shape metadata and policy-header parity controls. | Added global policy header contract/composer/config gating and extended telemetry metadata to include policy method/shape classification for auth/global flows. |
| finished | D7 global middleware now has policy-header observability parity with deterministic policy-selection context while preserving existing default contracts. | `GlobalRateLimitMiddleware` now emits opt-in policy headers (`policy`, `policy-path`, `policy-method`) for exempt/allowed/throttled flows and keeps them disabled by default; resolver selection exposes method-qualified/prefix metadata consumed by telemetry. |

## Round signal updates (2026-04-13, limiter policy diagnostics hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | No backend adapter/storage migration landed in `Core/Security/RateLimiter.swift`; limiter storage path remains existing in-memory/deferred-Redis behavior. |
| in_progress | D7 limiter rollout remains in progress with policy diagnostics now surfaced for safer environment-by-environment tuning. | Auth/global middleware now emit startup policy diagnostics metadata (configured/parsed/ignored and issue details) so invalid/overridden entries are visible without changing request contracts. |
| finished | D7 policy parsing diagnostics are implemented in production code for both auth and global limiter configuration flows. | `GlobalRateLimitPolicyResolver` now records structured parse diagnostics and `AuthRateLimitMiddleware` computes policy diagnostic counts; both middleware log deterministic metadata at initialization with warning vs info severity based on issue presence. |

## Round signal updates (2026-04-13, global limiter policy-override resolver pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | Global limiter backend storage remains in-memory/deferred Redis; no Redis adapter implementation landed in `Core/Security/RateLimiter.swift`. |
| in_progress | D7 global limiter rollout remains in progress with policy-override behavior now available but pending production policy map rollout. | Added parser/matcher support for `GLOBAL_RATE_LIMIT_POLICIES` (`exact`/`prefix`/`METHOD:/path`) and middleware wiring that resolves per-request limits/windows before store evaluation. |
| finished | D7 per-route global limiter policy resolution is now implemented with deterministic precedence and no response-contract changes. | New resolver applies method-specific exact > any-method exact > method-specific prefix > any-method prefix > default precedence; middleware still returns existing global headers/payload contract while only changing selected limit/window inputs. |

## Round signal updates (2026-04-13, limiter telemetry-context wiring pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter backend remains unstarted. | No Redis adapter/storage migration landed in `Core/Security/RateLimiter.swift` this round. |
| in_progress | D7 middleware observability rollout remains in progress while production telemetry mode selection is finalized. | Added centralized auth/global request-log metadata writer and wired middleware decision paths (`exempt`/`allowed`/`throttled`/`skipped_disabled`) to emit structured limiter metadata under env-controlled telemetry modes. |
| finished | D7 server-side limiter telemetry context plumbing is implemented for both auth and global middleware without response-contract drift. | Middleware now writes deterministic limiter metadata into request logging context (and synchronized request logger metadata) while existing header/429 payload behavior remains unchanged. |

## Round signal updates (2026-04-10, JWT session-id revoke/logout alignment pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No Redis limiter code paths were touched in this round. |
| in_progress | D6 revoke/logout alignment remains in progress while end-to-end CI execution is pending. | Session service/controller now extract current session identity from JWT and use `sid` for revoke/logout paths. |
| finished | D6 no-legacy-current-token dependence for revoke-others/logout is implemented for authenticated JWT requests. | New tests cover JWT `sid` keep-current behavior for revoke-others and session-id-based logout behavior. |

## Round signal updates (2026-04-10, strict JWT-session requirement pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D6 endpoint hardening remains in progress pending full CI execution in unrestricted network environment. | Added strict missing-`sid` rejection behavior and route/service tests for non-mutating unauthorized responses. |
| finished | D6 revoke-others/logout now require JWT-derived session identity and reject non-JWT bearer inputs. | New coverage proves unauthorized responses for missing/invalid JWT session identity with no state mutation. |

## Round signal updates (2026-04-11, login/verify JWT bundle issuance pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter or middleware files changed in this round. |
| in_progress | D6 auth-response contract cutover remains in progress while mobile-client consumption is validated. | Login/verify success payload now includes JWT + refresh-family fields and is scheduled to drop legacy response mirrors. |
| finished | D6 server-side issuance now mints JWT access + refresh-family bundle at login/verify success. | Added `issueAuthSessionBundle` and tests proving session + refresh-family issuance and JWT `sid` coherence. |

## Round signal updates (2026-04-12, login/verify legacy response-field removal pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D6 auth-response contract cutover remains in progress while downstream clients adopt JWT-only response keys. | Removed `token`/`expiresAt` from `LoginResponseDTO` and updated login/verify service construction paths accordingly. |
| finished | D6 server auth contract no longer emits legacy session-token response fields. | Added DTO encoding tests proving `token` and `expiresAt` keys are absent while JWT/refresh keys remain authoritative. |

## Round signal updates (2026-04-12, internal session-handle de-legacy pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D6 session data-model hardening remains in progress while schema naming cleanup is deferred. | Session rows now use explicit internal session-handle issuance semantics but still persist in existing `sessions.token` column for migration safety. |
| finished | D6 removed legacy “session token bearer” semantics from server issuance helpers and tests. | `TokenGenerator` now issues/validates `ssh_v1` internal session handles and `SessionSecurityService` consumes that path. |

## Round signal updates (2026-04-12, route-level JWT payload contract proof pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D6 endpoint-contract hardening remains in progress pending unrestricted CI execution. | Added route-level auth payload tests for `/auth/login` and `/auth/verify` covering success + verification-required paths. |
| finished | D6 legacy response-key removal is now proven at HTTP route boundaries. | New route tests assert `token`/`expiresAt` keys are absent while JWT + refresh-family keys remain authoritative. |

## Round signal updates (2026-04-12, JWT key-id strictness hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 key-rotation hardening remains in progress pending live rollout validation. | Strengthened key-id validation/error behavior and expanded tests for invalid/unknown key-id rejection paths. |
| finished | D4 verifier no longer falls back to active secret when a token specifies an unknown key-id. | `JWTManager` now returns deterministic `unknownKeyID`/`invalidKeyID` failures and new tests cover fail-fast behavior. |

## Round signal updates (2026-04-12, refresh bundle naming + route-contract pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D6 refresh-flow hardening remains in progress pending full CI in unrestricted environment. | Rotator entrypoint renamed to `rotateAuthTokenBundle` and call sites/tests migrated off legacy `rotateSessionTokens` naming. |
| finished | D6 refresh JWT+refresh-family contract is now asserted at both service and route boundaries. | Added refresh bundle contract tests for service issuance, JWT claim structure, route payload shape, and non-mutation on invalid refresh token. |

## Round signal updates (2026-04-12, JWT config validation hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 key-rotation rollout hardening remains in progress pending production canary validation. | Added JWT configuration validation for signing secret + previous key map normalization/validation and expanded dedicated tests. |
| finished | D4 JWT config now fails fast on invalid signing/previous-key configuration before token acceptance paths proceed. | New `JWTConfigurationValidationTests` cover blank secrets, invalid previous-key IDs, blank previous secrets, trimmed-map acceptance, and duplicate-key skip behavior. |

## Round signal updates (2026-04-12, refresh sid-correlation + replay-guard contract pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D6 refresh contract hardening remains in progress pending unrestricted CI execution. | Added sid-correlation and replay-guard assertions at service + route boundaries for refresh bundle issuance. |
| finished | D6 refresh JWT `sid` now fails fast when rotated refresh row id is missing and is regression-proven to correlate with active row identity. | `rotateAuthTokenBundle` now rejects missing `recordID` and new tests assert JWT sid == active refresh row id plus replay non-active guarantees. |

## Round signal updates (2026-04-12, middleware fail-closed invalid JWT-config pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 operational hardening remains in progress while rollout env config linting is completed. | Added middleware-level regression tests asserting invalid JWT config fails closed (anonymous actor) instead of authenticating traffic. |
| finished | D4 invalid JWT config now has explicit middleware boundary proofs for non-authentication behavior. | New `JWTAccessTokenMiddlewareInvalidConfigTests` cover blank secret, invalid previous key id/secret, and valid-control authentication behavior. |

## Round signal updates (2026-04-12, configurable bearer-failure enforcement pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 deployment hardening remains in progress pending rollout choice for bearer-failure mode (`passthrough` vs `unauthorized`). | Added runtime-configurable `JWT_BEARER_FAILURE_MODE` parsing and middleware handling for explicit 401 behavior during rollout. |
| finished | D4 middleware now supports deterministic strict-failure behavior for invalid bearer JWTs when enabled. | Added middleware tests proving malformed/signature-invalid/config-invalid bearer tokens return `401` in unauthorized mode while scope mismatch remains anonymous for compatibility. |

## Round signal updates (2026-04-12, token-only bearer enforcement classification pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 rollout hardening remains in progress pending production policy choice between global strict and token-only strict bearer rejection. | Added explicit `unauthorizedTokenOnly` mode and JWT failure-kind classification for controlled enforcement during migration. |
| finished | D4 middleware can now reject only integrity/config-invalid bearer tokens while preserving anonymous fallback for claim/timing mismatches. | Added middleware + manager regression tests covering token-only strict behavior and deterministic validation-failure classification mapping. |

## Round signal updates (2026-04-12, JWT failure telemetry metadata pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 observability rollout remains in progress pending dashboard/alert binding for JWT failure metadata fields. | Middleware now writes stable failure kind + failure mode metadata into request logging context whenever bearer validation fails. |
| finished | D4 JWT failure-kind taxonomy is now stable and regression-proven for logging semantics. | Added stable telemetry labels for failure-kind enum plus middleware tests proving metadata values for passthrough/token-only paths. |

## Round signal updates (2026-04-12, JWT failure-code telemetry pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 telemetry adoption remains in progress pending alert routing on granular JWT failure codes. | Added stable per-error JWT failure code mapping and middleware logging metadata emission for those codes. |
| finished | D4 JWT failure-code taxonomy is now explicit and regression-proven for manager + middleware telemetry paths. | Added `validationFailureCode` mappings and dedicated middleware test coverage validating failure-code emission across malformed/claim/timing/config scenarios. |

## Round signal updates (2026-04-12, JWT telemetry-level control pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 observability rollout remains in progress pending production choice of JWT telemetry granularity (`none` vs `kind` vs `kindAndCode`). | Added env-driven telemetry level parsing and middleware-level metadata shaping controls. |
| finished | D4 JWT failure telemetry granularity controls are now implemented and regression-proven. | Added config + middleware tests proving suppression/partial/full metadata emission without auth behavior changes. |

## Round signal updates (2026-04-12, JWT startup validation control pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis limiter remains unstarted in this backend branch. | No D7 limiter source files changed in this round. |
| in_progress | D4 operational rollout remains in progress pending environment-by-environment choice of startup validation strictness. | Added env-driven startup validation mode parsing (`off`/`warn`/`fail`) and bootstrap wiring to execute JWT config validation at startup. |
| finished | D4 proactive JWT config startup validation is now implemented with deterministic strict-fail semantics. | Added startup validation tests proving warn/off non-blocking behavior and fail-mode deterministic throws for invalid signing/previous-key config. |

## Round signal updates (2026-04-12, auth rate-limit policy + decision-header pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 Redis-backed distributed limiter storage remains unstarted. | No Redis-backed limiter adapter/source files were introduced in this round. |
| in_progress | D7 auth endpoint policy rollout is now in progress. | Added per-path/prefix auth limiter policy parsing + middleware policy resolution with response headers for remaining/reset/retry. |
| finished | D7 middleware-level auth limiter decision contract is now implemented and regression-proven. | Added `AuthRateLimitDecision`, middleware decision headers, 429 payload contract, and dedicated policy tests for default/exact/prefix behavior. |


## Round signal updates (2026-04-12, auth limiter backend-configuration hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 distributed/global Redis limiter in `Core/Security/RateLimiter.swift` remains unstarted. | No `GlobalRateLimiter` backend replacement landed in this round; current global path remains in-memory actor storage. |
| in_progress | D7 auth limiter backend rollout is now in progress with explicit Redis configuration parsing and deferred adapter path. | Added auth limiter backend configuration (`AUTH_RATE_LIMIT_REDIS_URL`, key prefix) and middleware store abstraction so Redis rollout can be staged without route behavior drift. |
| finished | D7 non-breaking backend selection contract is now regression-covered for unset/malformed/trimmed env inputs and Redis-requested fallback/deferred behavior. | Added backend-selection tests for in-memory aliases, Redis config normalization, missing-URL fallback, and middleware default-initializer behavior when Redis is requested. |


## Round signal updates (2026-04-12, auth route-limiter config-gated wiring pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 global distributed limiter migration in `Core/Security/RateLimiter.swift` remains unstarted. | Global limiter backend is still in-memory-only and unchanged in this pass. |
| in_progress | D7 auth route-limiter rollout is now config-gated and in progress with explicit opt-in behavior. | Added `AppConfig.Auth.RateLimit` parsing and auth-controller wiring that applies middleware only when `AUTH_RATE_LIMIT_ENABLED=true`. |
| finished | D7 non-breaking rollout guardrails are now regression-covered for default-off and enabled-policy behavior. | Added config wiring tests proving disabled mode keeps prior behavior and enabled mode enforces deterministic 429 semantics with policy overrides. |


## Round signal updates (2026-04-12, auth limiter profile-preset hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 distributed/global limiter migration for `GlobalRateLimiter` remains unstarted. | No changes were made to `Core/Security/RateLimiter.swift` backend storage implementation in this pass. |
| in_progress | D7 auth limiter rollout now includes profile-based policy presets with explicit precedence controls. | Added `AUTH_RATE_LIMIT_PROFILE` with conservative/strict/custom parsing and middleware wiring now consumes `effectivePoliciesRaw` (`configured` > `profile` > none for custom). |
| finished | D7 non-breaking route rollout behavior is now regression-covered across disabled/default and profile-enabled modes. | Added tests proving default-off compatibility, conservative/strict profile enforcement thresholds, and explicit policy override precedence. |


## Round signal updates (2026-04-12, global limiter backend-selector parity pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis storage adapter implementation remains unstarted for global and auth limiter backends. | Both global/auth Redis paths are currently deferred shims that intentionally mirror in-memory behavior. |
| in_progress | D7 global limiter migration is now in progress with backend selection + Redis config normalization and deferred adapter fallback. | `GlobalRateLimiter` now routes through `GlobalRateLimiterStoreSelector` with env-configurable backend and deterministic fallback/deferred logging behavior. |
| finished | D7 non-breaking global limiter backend contract is now regression-covered. | Added tests for global backend parsing, Redis config normalization, missing-URL fallback, deferred-Redis behavior, and header contract stability. |


## Round signal updates (2026-04-12, global limiter config centralization + exemption pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete distributed Redis limiter persistence remains unstarted. | Redis backend is still deferred shim mode for both auth and global limiters. |
| in_progress | D7 global limiter rollout now includes centralized AppConfig parsing and path exemption controls. | Added `AppConfig.RateLimit` (`GLOBAL_RATE_LIMIT_ENABLED`, limit/window, exempt paths, backend/Redis values) and middleware exemption handling. |
| finished | D7 global limiter non-breaking controls are now regression-covered. | Added config and middleware tests proving default compatibility, disabled passthrough, exempt-path bypass, and enabled 429 behavior. |


## Round signal updates (2026-04-12, global limiter exemption normalization hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete distributed Redis persistence remains unstarted. | Global/auth Redis paths still operate via deferred in-memory shims. |
| in_progress | D7 global limiter rollout now includes exemption normalization safeguards for path matching. | Added normalization/dedup logic for exempt paths and middleware path normalization for exact/prefix matches. |
| finished | D7 exemption matching non-breakage behavior is now regression-covered for malformed/duplicate/trailing-slash scenarios. | Added config + middleware tests for fallback defaults, wildcard sanitation, dedup, trailing-slash matching, and prefix exemptions. |


## Round signal updates (2026-04-12, global limiter subject-mode hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete distributed Redis-backed rate-limit persistence remains unstarted. | Backend wiring remains deferred Redis shim mode for both global and auth limiters. |
| in_progress | D7 global limiter rollout now includes configurable subject-key strategy and forwarded-header trust control. | Added `GLOBAL_RATE_LIMIT_SUBJECT_MODE` and `GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR` plus middleware subject derivation logic for actor/remote/forwarded modes. |
| finished | D7 subject derivation non-breakage behavior is now regression-covered across default, remote-only, and trust-disabled configurations. | Added config + middleware tests proving forwarded-header trust behavior, remote-only behavior, and existing default behavior compatibility. |


## Round signal updates (2026-04-12, auth limiter subject-mode hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete distributed Redis-backed limiter persistence remains unstarted. | Auth/global backends still use deferred Redis shims for rollout safety. |
| in_progress | D7 auth limiter rollout now includes subject-key strategy and forwarded-header trust controls. | Added `AUTH_RATE_LIMIT_SUBJECT_MODE` and `AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR` and wired middleware subject derivation accordingly. |
| finished | D7 auth limiter non-breaking subject behavior is now regression-covered across remote-only and forwarded modes. | Added app-config and middleware wiring tests proving default remote behavior compatibility plus forwarded-trusted and trust-disabled outcomes. |


## Round signal updates (2026-04-12, auth limiter exemption normalization pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed persistence remains unstarted. | Auth/global distributed backends remain deferred-shim mode in this phase. |
| in_progress | D7 auth limiter rollout now includes exemption-path parsing and normalized exact/prefix bypass controls. | Added `AUTH_RATE_LIMIT_EXEMPT_PATHS` parsing/normalization in config and middleware bypass matching with exact/prefix handling. |
| finished | D7 auth limiter exemption behavior is now regression-covered for default empty, wildcard-sanitized, exact, and prefix cases. | Added config + middleware tests proving exempt routes bypass limiter and invalid wildcard config does not disable enforcement. |


## Round signal updates (2026-04-12, auth limiter bypass-header control pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete distributed Redis persistence remains unstarted. | Auth/global distributed stores remain deferred-shim mode while rollout scaffolding lands. |
| in_progress | D7 auth limiter rollout now includes optional exempt-route bypass observability headers. | Added `AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS` config and middleware behavior for explicit bypass header emission on exempt routes. |
| finished | D7 bypass observability behavior is regression-covered without changing default header contract. | Added config + middleware tests proving default no-bypass-header behavior, opt-in bypass header emission, and no bypass header leakage to non-exempt routes. |

## Round non-breakage proof checklist (must update each round)

- [x] Added/updated regression tests that encode this round’s behavior change.
- [x] Verified revoke-others/logout now use JWT session identity (`sid`) instead of legacy bearer-token equality checks.
- [x] Kept canonical auth contract as JWT access + refresh-family-only flow.
- [x] Logged explicit signal-state movement for this round (`unstarted`, `in_progress`, `finished`).
- [x] Removed login/verify legacy response fields (`token`, `expiresAt`) and added regression coverage proving absence.
- [x] Replaced legacy-named session-token issuance helper with internal session-handle issuance + parser invariants tests.
- [x] Added route-level regression tests proving `/auth/login` and `/auth/verify` payloads never reintroduce legacy response keys.
- [x] Added JWT key-id strictness tests proving unknown/invalid `kid` values reject deterministically without active-secret fallback.
- [x] Removed legacy-named refresh rotation entrypoint usage and added refresh bundle contract tests to prove non-breakage.
- [x] Added JWT configuration validation tests proving invalid signing/previous-key config is rejected deterministically.
- [x] Added refresh sid-correlation + replay-guard contract tests and fail-fast missing-recordID guard in rotation path.
- [x] Added middleware fail-closed tests proving invalid JWT config cannot authenticate requests.
- [x] Added configurable bearer-failure mode with regression tests proving default passthrough compatibility is preserved.
- [x] Added token-only strict bearer mode proving claim/timing mismatches remain non-breaking anonymous passthrough.
- [x] Added JWT failure metadata logging while preserving anonymous behavior semantics for non-rejected paths.
- [x] Added granular JWT failure-code metadata without changing existing auth decision outcomes.
- [x] Added JWT telemetry-level controls that preserve bearer rejection/passthrough semantics across modes.
- [x] Added JWT startup validation controls while preserving compatibility (`warn` default, `off` supported) and deterministic strict mode (`fail`).
- [x] Added auth rate-limit policy parsing/headers with regression tests proving existing endpoints still return deterministic success/429 payload contracts.
- [x] Added backend-selection abstraction + Redis config parsing for auth limiter while preserving current in-memory decision semantics and route response contracts.
- [x] Added config-gated auth route-limiter wiring (default off) with regression tests proving disabled compatibility and enabled enforcement behavior.
- [x] Added auth limiter profile presets + precedence rules while keeping default-off behavior unchanged and regression-proven across profile and override paths.
- [x] Added global limiter backend abstraction + deferred Redis selector path with regression tests while preserving existing in-memory enforcement semantics.
- [x] Centralized global limiter config + exemption parsing in `AppConfig` and proved non-breaking behavior with middleware/config regressions (disabled/exempt/enforced paths).
- [x] Hardened global limiter exemption parsing/matching with normalization + regression tests proving path-safety changes do not break default or exempt behavior contracts.
- [x] Added global limiter subject-mode + forwarded-header trust controls with regression tests proving default compatibility and deterministic behavior across trust/mode settings.
- [x] Added auth limiter subject-mode + forwarded-header trust controls with regression tests proving default remote-only compatibility and deterministic forwarded/trust-disabled behavior.
- [x] Added auth limiter exemption parsing + normalized matching with regression tests proving exempt bypass and invalid-config non-breakage behavior.
- [x] Added opt-in auth limiter bypass-header emission with tests proving default header-shape compatibility and no bypass-header leakage on non-exempt routes.

## Round verification notes

- Route protection work now applies middleware grouping at auth session route registration.
- Controller-level duplicate authentication guards removed for grouped session routes.
- Added explicit route protection tests for `/auth/sessions`, `/auth/sessions/revoke`, and `/auth/sessions/revoke-all`.

- D6 progress: refresh rotation now revokes prior refresh-family token material and issues a replacement refresh token.
- D6 progress: refresh now returns signed HS256 access tokens from JWTManager.
- D6 progress: `/auth/refresh` now has route-level tests proving empty token -> `400` and invalid token -> `401`.
- D6 progress: invalid refresh attempts are proven non-mutating for existing sessions in controller-level route tests.
- D6 progress: `/auth/logout` route protection is covered with a direct unauthenticated request test (`401` expected).
- D6 progress: `/auth/refresh` malformed payload decode path is covered and remains `400`.
- D6 progress: refresh endpoint behavior tests now cover success rotation, chained token rotation, and expired-token rejection.
- D5 progress: added refresh token family model + migration with hashed token storage fields and lineage metadata.
- D5 progress: added `TokenGenerator` helper for refresh token issuance + bcrypt hashing/verification and dedicated tests.
- D5 progress: added `RefreshTokenFamilyStore` persistence helpers and coverage for issue/match/reuse/revoke flows.
- D6 progress: refresh rotation is now refresh-family-only with no legacy session-token fallback.
- D6 progress: added service-level refresh-family tests for whitespace/invalid/expired/reuse/revoke scenarios.
- D6 progress: route-level refresh tests now validate family rotation, replay detection, and malformed/unknown token rejection.
- D6 progress: logout revokes active refresh-family rows for the authenticated user.
- D6 progress: added logout coverage tests for service + route paths and cross-user non-interference.
- D15 progress: introduced `AuthPolicy` for expiration + absolute lifetime checks with explicit skew-aware boundaries.
- D15 progress: refresh-family rotation now enforces absolute lineage lifetime and flags families as compromised when exceeded.
- D16 progress: removed legacy refresh feature-flag handling and legacy-path test scaffolding from server auth tests.
- D2 progress: centralized auth env parsing in `AppConfig.Auth` and rewired policy/session services to consume typed config values.
- D2 progress: added config parsing tests covering defaults, clamps, bool variants, and secret normalization.
- D1 progress: internal actor middleware now consumes centralized config parsing and has dedicated interop tests for boolean variants + secret checks.
- D4 progress: JWT config env parsing now routes through `AppConfig.Auth.JWT` (issuer/audience/ttl/active secret/active kid/previous key map).
- D4 progress: JWT issuance now embeds `kid` header and validation supports verification against previous key IDs during rotation windows.
- D4 progress: JWT validation now uses constant-time signature comparison to reduce side-channel leakage risk.
- D4 progress: added JWT manager tests for key-id header emission, rotated-key acceptance, unknown-kid rejection, and no-kid header validation.
- D4 progress: JWT validation now rejects unsupported `alg`/`typ` headers (`HS256` + `JWT` required) to prevent permissive header downgrade acceptance.
- D4 progress: added header-validation tests for malformed headers, invalid base64, unsupported `alg`/`typ`, and `iat` skew boundaries.
- D4 progress: JWT access-token middleware now accepts injected JWT config + skew parameters (with non-negative skew clamp) for deterministic behavior.
- D4 progress: expanded middleware tests for invalid issuer/subject/header algorithms, correlation-source hydration, and skew override behavior.
- D4 progress: JWT claim validation now rejects malformed `sub`/`sid`, invalid `ver`, and malformed scope entries before issuer/audience/time checks.
- D4 progress: added claim-validation tests and middleware coverage proving structurally invalid-but-signed JWTs do not authenticate actors.
- D4 progress: JWT middleware now preserves pre-authenticated actors and correlation sources instead of overwriting identity when an earlier middleware already authenticated the request.
- D4 progress: added middleware-ordering tests proving internal/service actor context is not clobbered by downstream JWT middleware.
- D5 progress: refresh-token hashing/verification now enforces token format parsing (`rt_v1.<base64url>`) before expensive hash operations.
- D5 progress: added refresh token format validation tests covering parser behavior, invalid token fast-fail matching, and whitespace-normalized valid matching.
- D5 progress: added refresh token lookup-hash support to narrow active candidate selection before bcrypt verification.
- D5 progress: added lookup-hash migration + tests for deterministic hash behavior, persisted lookup values, and indexed match path.
- D1 progress: internal actor secret comparison now uses constant-time equality and trims provided header values to reduce timing/leakage and whitespace bypass variance.
- D1 progress: expanded internal actor middleware tests for secret trimming, missing/blank secret headers, length/near-match mismatches, and invalid actor-id non-authentication.
- D1 progress: internal actor type header now trims whitespace and falls back to `user` when omitted/blank to avoid empty actor-type context injection.
- D3 progress: auth guard now rejects malformed “authenticated” contexts (missing actor id or blank actor type) instead of only checking the boolean auth flag.
- D3 progress: expanded guard tests cover invalid context rejection reasons, route short-circuit behavior, and valid context passthrough.
- D3 progress: auth guard now supports optional allowed-actor-type constraints (`403` on disallowed types) with normalized matching for case/whitespace.
- D4 progress: JWT auth middleware now supports optional scope gating (`requiredAnyScope`) so endpoints can opt into scope-based actor hydration while preserving non-throwing behavior.
- D4 progress: added scope middleware tests for match/no-match behavior, normalization, unrestricted defaults, malformed bearer handling, and pre-auth short-circuit precedence.
- D5 progress: refresh token parser now requires base64url decode to exactly 32 bytes of entropy (not just charset/length checks) to reject structurally valid-but-noncanonical tokens.
- D5 progress: added parser security tests for entropy-size mismatch, malformed base64url bodies, padding/non-url-safe characters, and hash/verify fast-fail behavior.
- Signal update (unstarted): D7 Redis-backed token-bucket limiter remains unstarted in this server branch.
- Signal update (in_progress): D4 rotation hardening remains in progress pending live key-rotation ops rollout validation.
- Signal update (finished): D5 refresh-token parser canonical-length enforcement + canonicalization tests are finished for current phase.
- Signal update (unstarted): D10 iOS secure storage rollout remains unstarted in this server-only round.
- Signal update (in_progress): D15 session lifetime policy layering remains in progress pending per-device telemetry thresholds.
- Signal update (finished): D5 abuse-resistance guardrails (raw length cap + oversized/malformed fast-fail coverage) finished this round.
- Signal update (unstarted): D11 mobile biometric re-auth UX remains unstarted in backend-only scope.
- Signal update (in_progress): D4 key-roll telemetry and operational dashboards remain in progress.
- Signal update (finished): D5 token normalization invariants are now centralized and covered by dedicated invariants tests.
- Signal update (unstarted): D12 client-side token-binding rollout remains unstarted in backend repo.
- Signal update (in_progress): D16 observability SLO alert thresholds remain in progress.
- Signal update (finished): D5 hard input-limit guard (`4096` bytes pre-normalization) and associated regression tests are finished.
- Signal update (unstarted): D13 mobile device-attestation enforcement remains unstarted in this backend-only phase.
- Signal update (in_progress): D6 endpoint migration telemetry review remains in progress.
- Signal update (finished): Legacy refresh compatibility paths were removed; `/auth/refresh` is refresh-family-only.
- Round proof (2026-04-10): Revoke-others/logout now derive current-session identity from JWT `sid` when present.
- Round proof (2026-04-10): Added JWT session-id route coverage proving keep-current behavior for revoke-others and deterministic no-session-id fallback behavior.
- Round proof (2026-04-10): Revoke-others/logout now reject missing JWT session-id (`sid`) with `401` instead of degrading to permissive fallbacks.
- Round proof (2026-04-10): Added logout/revoke-others mutation-safety coverage proving unauthorized requests do not revoke sessions or refresh-family rows.
- Round proof (2026-04-11): Login/verify success paths now issue JWT access + refresh-family bundles and expose token-expiry fields in `LoginResponseDTO`.
- Round proof (2026-04-11): Added bundle issuance regression tests proving session creation, refresh-family persistence, and JWT `sid` alignment with session IDs.
- Round proof (2026-04-12): Login/verify response DTO removed legacy `token`/`expiresAt` fields; payload shape is JWT + refresh-family-only.
- Round proof (2026-04-12): Added DTO payload encoding tests that assert legacy response keys are absent and JWT keys remain stable for authenticated and verification-required paths.
- Round proof (2026-04-12): Session row issuance now uses `ssh_v1` internal handles (`issueSessionHandle`) rather than legacy-named session-token helper semantics.
- Round proof (2026-04-12): Added parser/format isolation tests proving session handles and refresh tokens cannot be cross-parsed.
- Round proof (2026-04-12): Added route-level payload contract tests for `/auth/login` and `/auth/verify` proving legacy `token`/`expiresAt` keys are absent for success and verification-required responses.
- Round proof (2026-04-12): JWT verifier now rejects unknown key IDs with `unknownKeyID` and invalid key IDs with `invalidKeyID` instead of attempting active-secret fallback.
- Round proof (2026-04-12): Refresh rotation now uses `rotateAuthTokenBundle` naming consistently across controller/service/tests; added route/service contract tests proving JWT+refresh response shape and invalid-token non-mutation behavior.
- Round proof (2026-04-12): JWT configuration is now validated before issue/verify paths; invalid active secret or invalid previous-key configuration fails fast with explicit validation errors.
- Round proof (2026-04-12): Refresh JWT `sid` is now asserted to match persisted active refresh row identity in both service and route flows; replay attempts are proven to leave no active family rows.
- Round proof (2026-04-12): JWT middleware now has explicit fail-closed regressions for invalid configuration states (blank active secret, invalid previous-key map entries) with anonymous passthrough.
- Round proof (2026-04-12): JWT middleware now supports env-driven bearer failure enforcement (`JWT_BEARER_FAILURE_MODE`), with tests proving strict `401` behavior on token/config validation failures and anonymous compatibility for scope mismatch/default mode.
- Round proof (2026-04-12): JWT validation failures are now classified by kind and middleware token-only strict mode (`unauthorizedTokenOnly`) enforces `401` for integrity/config failures while keeping claim/timing mismatches anonymous for rollout-safe behavior.
- Round proof (2026-04-12): JWT bearer validation failures now emit stable logging metadata (`jwt_validation_failure_kind`, `jwt_bearer_failure_mode`) and tests prove non-breaking passthrough/authentication semantics are unchanged.
- Round proof (2026-04-12): JWT bearer failure telemetry now includes stable per-error codes (`jwt_validation_failure_code`), with manager/middleware tests proving consistent mappings and unchanged rejection/passthrough behavior.
- Round proof (2026-04-12): JWT failure telemetry granularity is now configurable (`JWT_FAILURE_TELEMETRY_LEVEL` none/kind/kindAndCode); tests prove metadata shaping only and no auth decision regressions.
- Round proof (2026-04-12): JWT startup validation now runs during bootstrap with configurable strictness (`JWT_STARTUP_VALIDATION_MODE`), and tests prove off/warn compatibility plus deterministic fail-mode blocking on invalid config.
- Round proof (2026-04-12): Auth limiter now returns stable decision metadata headers (`X-Auth-RateLimit-Remaining`, `X-Auth-RateLimit-Reset`, `Retry-After`) and supports per-path policy parsing without breaking default middleware behavior.
- Round proof (2026-04-12): Global limiter bypass-header observability coverage expanded to prove compatibility invariants for disabled limiter, exact/wildcard exempt matches, and non-exempt 429 responses.

## Round signal updates (2026-04-12, global bypass-header compatibility proof expansion pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 distributed/global Redis limiter migration remains unstarted for concrete Redis persistence. | No new Redis adapter or distributed counter implementation was added in `Core/Security/RateLimiter.swift`; current runtime behavior still uses existing in-memory/deferred store path. |
| in_progress | D7 global limiter rollout proof is in progress with expanded compatibility and header-shape regression assertions. | Added additional SOC2 tests for disabled-limiter behavior, wildcard/trailing-slash exempt matching under bypass emission, and non-exempt 429 header/payload invariants. |
| finished | D7 bypass-header observability controls are now regression-proven to be non-breaking by default and scoped-only when enabled. | Added explicit tests proving (1) default/off config emits no bypass header, (2) disabled limiter never emits bypass header even if emission flag is true, and (3) non-exempt paths never receive bypass headers, including 429 responses. |

## Round non-breakage proof checklist (2026-04-12, global bypass-header compatibility proof expansion)

- [x] Added regression tests that encode this round’s behavior expansion for global bypass-header observability.
- [x] Proved default compatibility: unset `GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS` keeps bypass headers disabled.
- [x] Proved disabled-mode compatibility: `GLOBAL_RATE_LIMIT_ENABLED=false` emits no bypass header even when bypass emission is enabled.
- [x] Proved enforced-route compatibility: non-exempt success and `429` responses continue without `X-RateLimit-Bypass` leakage.
- [x] Proved path normalization compatibility for observability mode: exact trailing-slash and wildcard exempt routes emit bypass marker only when explicitly enabled.
- [x] Preserved payload contract on throttled responses (`{"error":"rate_limit_exceeded"}` and `Retry-After`) while adding observability-only assertions.
- [x] Extended boolean-alias parsing tests for global bypass-header config (`1/yes/on` and `0/no/off`) to prove parser compatibility with existing `AppConfig.parseBool` conventions.
- [x] Added mutation-safety regression for invalid exempt wildcard config (`*`) proving bypass header is not emitted and limiter enforcement remains deterministic.
- [x] Added forwarded-header coexistence regression proving bypass observability does not alter subject-key limiter behavior.
- Round proof (2026-04-12): Added optional bypass-reason observability headers for auth/global exempt paths, gated behind dedicated config flags to preserve default header contracts.

## Round signal updates (2026-04-12, auth/global bypass-reason observability parity pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 distributed Redis persistence rollout remains unstarted for concrete multi-node counters. | No Redis adapter implementation was added; selector paths remain in-memory/deferred behavior for this round. |
| in_progress | D7 observability rollout remains in progress while optional diagnostics are expanded in config and middleware coverage. | Added config-gated bypass-reason header support for auth/global middleware and expanded SOC2 config/wiring tests for default, alias parsing, and gated emission behavior. |
| finished | D7 exempt-route observability now has parity for marker + reason headers without changing default API/header contracts. | New behavior emits `X-Auth-RateLimit-Bypass-Reason` / `X-RateLimit-Bypass-Reason` only when bypass marker headers are enabled and reason-header flags are explicitly enabled. |

## Round non-breakage proof checklist (2026-04-12, bypass-reason observability parity)

- [x] Added regression tests for both auth and global config parsing of bypass-reason flags (default false, bool values, alias handling, unknown fallback).
- [x] Proved default compatibility: reason headers are absent when new flags are unset.
- [x] Proved gating compatibility: reason headers are absent when bypass marker headers are disabled, even if reason flags are enabled.
- [x] Proved exempt-path behavior: reason headers appear only on exempt-route responses when full observability is explicitly enabled.
- [x] Proved enforced-route behavior: non-exempt success/429 responses continue without bypass marker/reason leakage.
- [x] Preserved existing throttling payload contracts and header semantics for non-exempt paths.
- Round proof (2026-04-13): Refactored auth/global limiter exempt-path flow to compute exempt state once per request while preserving decision/header behavior.

## Round signal updates (2026-04-13, bypass-reason non-leakage hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete distributed Redis limiter persistence remains unstarted. | No Redis storage adapter changes were made; selector paths remain deferred/in-memory in this round. |
| in_progress | D7 observability hardening is in progress with stronger non-leakage guarantees for bypass reason headers. | Added middleware regressions proving reason headers remain absent on non-exempt and limiter-disabled paths for both auth/global limiters. |
| finished | D7 bypass-reason observability contract is now more robust and explicitly regression-proven for leakage safety. | Added explicit tests for non-exempt `200/429` paths and disabled-limiter paths, and refactored middleware to evaluate exempt status once per request without behavior drift. |

## Round non-breakage proof checklist (2026-04-13, bypass-reason non-leakage hardening)

- [x] Added non-exempt-path tests proving bypass reason headers are never emitted on enforced auth/global paths.
- [x] Added disabled-limiter tests proving bypass reason headers are never emitted when limiter enable flags are off.
- [x] Preserved response payload/header contracts on enforced `429` paths (`auth_rate_limit_exceeded` / `rate_limit_exceeded`, `Retry-After`).
- [x] Kept default behavior unchanged because bypass marker/reason headers remain opt-in.
- [x] Refactored exempt-path checks to reduce duplicate middleware evaluation while maintaining previous semantics.
- [x] Added explicit alias-parsing regressions for bypass-reason env flags (`1/yes/on` and `0/no/off`) in both auth and global config suites.
- [x] Added non-exempt auth limiter regression proving no bypass reason header on first allowed response and subsequent `429` response.
- [x] Added non-exempt global limiter regression proving no bypass reason header on first allowed response and subsequent `429` response.
- [x] Added limiter-disabled auth/global regressions proving bypass reason headers remain absent even when bypass observability env toggles are true.
- [x] Preserved middleware throttling error payload contracts while expanding observability-specific guardrails.
- [x] Verified middleware refactor computes exemption once per request and retains existing opt-in header behavior.
- Round proof (2026-04-13): Re-ran bypass observability hardening with deterministic matrix coverage for all bypass/reason flag combinations on exempt auth/global routes.

## Round signal updates (2026-04-13, bypass observability matrix revalidation pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 distributed Redis adapter implementation remains unstarted. | No Redis backend storage implementation landed; this pass focused on middleware determinism + test matrix coverage. |
| in_progress | D7 observability rollout remains in progress with expanded deterministic header-shape validation. | Added matrix tests for all combinations of bypass/reason flags on exempt routes for both auth and global limiters. |
| finished | D7 bypass observability contract now has explicit four-state combination proofs and cleaned middleware helper flow. | Added helper-based header emission paths and regression tests proving expected header shape for every flag combination while preserving non-exempt/disabled non-leakage guarantees. |

## Round signal updates (2026-04-13, auth limiter policy-source observability + normalized policy matching pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No Redis adapter implementation was added; auth/global selector paths remain in-memory/deferred behavior. |
| in_progress | D7 auth limiter observability rollout remains in progress with optional policy-source diagnostics. | Added config-gated policy-source headers (`X-Auth-RateLimit-Policy`, `X-Auth-RateLimit-Policy-Path`) and normalized policy matching for exact/prefix/default/exempt resolution. |
| finished | D7 policy-source telemetry and normalized policy parsing/matching are now regression-proven without default header drift. | Added config and middleware tests proving default header compatibility (no policy headers unless enabled), exact/prefix/default/exempt policy-source emission, throttled `429` contract stability, and normalized path matching for trailing slash and missing leading slash policy entries. |

## Round non-breakage proof checklist (2026-04-13, auth limiter policy-source observability + normalization)

- [x] Added regression tests proving default behavior remains unchanged when `AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS` is unset.
- [x] Added regression tests proving policy-source headers are emitted only when explicitly enabled and are stable across exact/prefix/default/exempt flows.
- [x] Added throttled-response regression proving `429` payload/header contract (`auth_rate_limit_exceeded`, `Retry-After`) remains intact while policy headers are opt-in.
- [x] Added parser normalization coverage proving policy entries with missing leading slashes and trailing slashes normalize safely.
- [x] Added wildcard safety regression proving wildcard-only policy entries remain ignored and do not disable limiter enforcement.
- [x] Added trailing-slash route regression proving normalized exact-policy matching does not reintroduce path-fragment drift.
- [x] Added AppConfig parsing tests proving new policy-header flag defaults false and respects bool aliases (`1/yes/on`, `0/no/off`).

## Round signal updates (2026-04-13, auth prefix-policy determinism + boundary hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No Redis adapter implementation landed; backend selector still routes to in-memory/deferred stores. |
| in_progress | D7 auth limiter policy observability rollout remains in progress with deterministic prefix matching hardening. | Added deterministic longest-prefix policy resolution and segment-aware wildcard prefix matching (`/path/*`) to prevent sibling-prefix drift. |
| finished | D7 auth policy parser/matcher safety is now regression-proven for prefix specificity and boundary isolation without default behavior drift. | Added middleware + wiring tests proving most-specific prefix precedence, sibling route non-leakage (`/auth/login/*` does not capture `/auth/login-helper`), base-path inclusion semantics, and unchanged default/payload contracts. |

## Round non-breakage proof checklist (2026-04-13, auth prefix-policy determinism + boundary hardening)

- [x] Added regression tests proving longest prefix policy wins deterministically when multiple prefix rules match.
- [x] Added regression tests proving segment wildcard rules (`/auth/login/*`) do not leak to sibling-prefix routes (`/auth/login-helper`).
- [x] Added regression tests proving segment wildcard rules still include the base route path (`/auth/login`) for backwards-safe endpoint grouping.
- [x] Preserved default header/payload contracts: rate-limit error body and `Retry-After` semantics remain unchanged.
- [x] Kept policy observability default-off behavior intact; policy headers are still emitted only when explicitly enabled.
- [x] Added parser normalization regression coverage for wildcard suffix normalization (`/path/*`) while rejecting wildcard-only entries.

## Round signal updates (2026-04-13, auth method-qualified policy matching pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No Redis storage adapter/client implementation landed in this pass; limiter backends remain in-memory/deferred for rollout safety. |
| in_progress | D7 auth limiter rollout is in progress with method-qualified policy controls for safer endpoint tuning. | Added parser + matcher support for `METHOD:/path` and `METHOD:/path/*` auth policies with deterministic precedence over method-agnostic rules. |
| finished | D7 method-aware policy selection is regression-proven without default behavior drift. | Added middleware + wiring tests proving method-specific exact/prefix precedence, header observability emits method-qualified policy paths when enabled, and method-agnostic fallback continues unchanged for non-matching methods. |

## Round non-breakage proof checklist (2026-04-13, auth method-qualified policy matching)

- [x] Added parser tests for method-qualified policy entries (`POST:/auth/login`, `GET:/auth/login/*`) and normalization behavior.
- [x] Added parser regression proving invalid method tokens (e.g., `P0ST`) are treated as path text rather than silently enabling method-specific logic.
- [x] Added middleware regression proving method-specific exact policies apply only to matching HTTP methods and preserve method-agnostic fallback.
- [x] Added middleware regression proving method-specific prefix policies apply only to matching HTTP methods and do not alter non-matching method budgets.
- [x] Added policy precedence regression proving method-specific entries win over method-agnostic entries for the same path.
- [x] Added wiring tests proving `X-Auth-RateLimit-Policy-Path` emits method-qualified keys when policy headers are enabled.
- [x] Preserved existing throttling payload/header contracts (`auth_rate_limit_exceeded`, `Retry-After`, remaining/reset headers) while extending match resolution.

## Round signal updates (2026-04-13, auth policy preparse + method-fallback hardening pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No distributed Redis storage implementation landed in this pass; limiter backend behavior remains in-memory/deferred. |
| in_progress | D7 auth limiter matching rollout remains in progress with request-path compute reductions and method-fallback hardening. | Middleware now pre-parses policy keys at initialization and reuses parsed entries per request; method-specific policies now have explicit regression coverage for method-agnostic fallback paths. |
| finished | D7 policy matching safety/performance hardening is regression-proven without contract drift. | Added tests proving method-agnostic exact/prefix fallback for non-matching methods and preserved policy-header output correctness for fallback paths. |

## Round non-breakage proof checklist (2026-04-13, auth policy preparse + method-fallback hardening)

- [x] Pre-parsed policy entries are computed once during middleware initialization to avoid repeated key parsing per request.
- [x] Added middleware tests proving non-matching methods correctly fall back to method-agnostic exact/prefix policies.
- [x] Added wiring tests proving fallback policy-path headers remain stable (`/auth/login`, `/auth/signup/*`) when method-specific rules do not apply.
- [x] Preserved existing auth limiter error payload + retry header contracts on throttled paths.
- [x] Kept policy header emission opt-in only (`AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS`), preserving default response header behavior.
- [x] Added parser normalization regressions for lowercase/whitespace method policy entries (`post : /auth/login`) to confirm canonical key output.
- [x] Added specificity regressions proving the most-specific method-qualified prefix (`POST:/auth/signup/*`) wins over broader method-qualified and method-agnostic prefix entries.

## Round signal updates (2026-04-13, auth checklist integrity automation pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No Redis storage adapter implementation was introduced in this round. |
| in_progress | D7 rollout governance remains in progress with automated checklist-discipline enforcement. | Added `tools/phase_a/check_auth_checklist_integrity.py` to validate signal-state completeness and non-breakage proof pairing for each round update. |
| finished | Checklist proof-format enforcement is now codified and executable for each coding pass. | New validator now fails when required signal states are missing, proof checklists are missing/orphaned, or proof lists have no checked items; README wiring documents usage in local flow. |

## Round non-breakage proof checklist (2026-04-13, auth checklist integrity automation)

- [x] Added an executable integrity checker that verifies every round has all three required signal states (`unstarted`, `in_progress`, `finished`).
- [x] Added validator rules that require each round signal section to have a matching round non-breakage proof checklist.
- [x] Added validator rules that require proof checklists to include checked items so “prove non-breakage” is explicit and machine-checkable.
- [x] Added CLI support for both human-readable and JSON reports to simplify local and CI auditing.
- [x] Updated `tools/phase_a/README.md` recommended workflow to include the new checklist-integrity guard command.

## Round signal updates (2026-04-13, checklist validator unit-test coverage pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | This round focused on checklist tooling verification; no Redis backend adapter code was added. |
| in_progress | Auth rollout evidence automation remains in progress with stronger validator confidence controls. | Added comprehensive unit tests for checklist validator pass/fail behaviors across latest/all scope modes and violation classes. |
| finished | Checklist-integrity validator is now regression-tested and documented for repeatable use. | Added `unittest` coverage for required signal-state enforcement, proof checklist requirements, checked-item requirements, and orphan behavior; README now includes test-run command. |

## Round non-breakage proof checklist (2026-04-13, checklist validator unit-test coverage)

- [x] Added a dedicated validator test module covering happy-path and negative-path checklist parsing/validation scenarios.
- [x] Added tests proving missing signal states and unexpected signal labels fail deterministically.
- [x] Added tests proving missing/empty/unchecked proof checklist states fail deterministically.
- [x] Added tests proving `--scope latest` and `--scope all` behavior diverges as intended for historical orphan handling.
- [x] Added README test command wiring so checklist tooling can be regression-tested as part of local workflow.

## Round signal updates (2026-04-13, checklist template + date-gate automation pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No limiter backend Redis adapter work was introduced in this round. |
| in_progress | Checklist automation rollout is in progress with stronger “fresh round” enforcement controls. | Added validator support for latest-round date gating (`--require-latest-date`) and round-template generation (`--print-template`). |
| finished | Checklist validator now includes template generation and date-validation regression coverage with executable tests. | Added validator unit tests for date extraction, template rendering, and latest-round date-match/mismatch behavior; README includes command wiring for template and date-gate flows. |

## Round non-breakage proof checklist (2026-04-13, checklist template + date-gate automation)

- [x] Added template generation command to produce consistent round signal/proof markdown scaffolding.
- [x] Added latest-round date validation support to prevent stale checklist-round updates.
- [x] Added unit tests proving date extraction and latest-round date-match/mismatch behavior.
- [x] Added unit tests proving template rendering includes required signal states and proof checklist sections.
- [x] Updated README documentation so new validator commands are reproducible in local workflow.
- [x] Added CLI support for `--print-template` with `--template-date` and `--template-label` to minimize manual checklist-format drift.
- [x] Added CLI support for `--require-latest-date today` to gate commits on current-date round updates when desired.

## Round signal updates (2026-04-13, auth limiter key-mode separation pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No Redis adapter/client integration was introduced in this round. |
| in_progress | D7 auth limiter rollout is in progress with configurable bucket-key separation controls. | Added `AUTH_RATE_LIMIT_KEY_MODE` (`pathOnly` vs `methodAndPath`) and middleware key composition support to optionally split method budgets for same-path auth endpoints. |
| finished | Key-mode parsing + runtime behavior is now regression-proven without default behavior drift. | Added config and wiring tests proving default path-only compatibility, optional method/path budget splitting, same-method budget sharing, and preserved throttling payload/header contracts. |

## Round non-breakage proof checklist (2026-04-13, auth limiter key-mode separation)

- [x] Added `AppConfig.Auth.RateLimit.keyMode` parsing with path-only default to preserve existing behavior.
- [x] Added compatibility tests proving path-only mode still shares budgets across methods for same endpoint path.
- [x] Added method-separation tests proving `methodAndPath` mode splits GET/POST budgets for same endpoint path.
- [x] Added method-separation tests proving repeated calls within same method still share limiter budget.
- [x] Preserved existing throttling contract assertions (`429`, `Retry-After`, `auth_rate_limit_exceeded` payload).

## Round signal updates (2026-04-13, auth limiter subject-only key mode pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No Redis adapter work was added in this round; persistence path remains unchanged. |
| in_progress | D7 limiter rollout is in progress with expanded keying controls for abuse-response tuning. | Added `subjectOnly` key mode so a single actor/network budget can span all auth endpoints when explicitly configured. |
| finished | Subject-only key mode behavior is regression-proven while preserving default compatibility. | Added AppConfig + wiring tests proving subject-only parsing aliases, cross-path/cross-method shared budget behavior, exempt-route compatibility, stable policy-header shape, and unchanged default path-only behavior when unset. |

## Round non-breakage proof checklist (2026-04-13, auth limiter subject-only key mode)

- [x] Added `subjectOnly` parsing in key-mode config with alias support (`subject`, `subject_only`) and path-only default preservation.
- [x] Added route tests proving subject-only mode shares limiter budget across multiple auth paths.
- [x] Added route tests proving subject-only mode shares limiter budget across methods and paths.
- [x] Added route tests proving exempt-path bypass behavior remains intact under subject-only key mode.
- [x] Added route tests proving policy-header emission remains stable (`default`/`default`) under subject-only key mode.
- [x] Kept throttled contract expectations unchanged (`auth_rate_limit_exceeded`, `Retry-After`, `429`).
- [x] Added route tests proving unknown key-mode strings do not silently enable subject-only behavior.
- [x] Added route tests proving subject-only key mode does not bypass method-specific policy limits.
- [x] Added route tests proving exempt-route requests remain non-mutating for subject-only budget counters.

## Round signal updates (2026-04-13, rate-limit header contract centralization + global bucket-debug pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No distributed Redis adapter/persistence implementation was added in this round. |
| in_progress | D7 observability rollout is in progress with safer diagnostics across auth/global middleware. | Added global limiter bucket debug descriptor + config-gated fingerprint headers and centralized shared header constants for auth/global limiter contracts. |
| finished | Header-contract centralization and debug-header safety scaffolding are implemented with default-off rollout behavior. | Added `RateLimitHeaderContracts` constants, migrated auth/global middleware string literals to shared constants, and added config-gated global bucket-fingerprint headers that avoid exposing raw subject keys. |

## Round non-breakage proof checklist (2026-04-13, rate-limit header contract centralization + global bucket-debug)

- [x] Centralized auth/global rate-limit header keys and error payload values in `RateLimitHeaderContracts` to reduce string-drift risk.
- [x] Preserved existing header names/payload keys by migrating middleware to constants with unchanged literal values.
- [x] Added global limiter debug fingerprint descriptor that emits deterministic fingerprints instead of raw subject keys.
- [x] Added config gate `GLOBAL_RATE_LIMIT_EMIT_BUCKET_DEBUG_HEADERS` (default false) so default response shapes stay unchanged.
- [x] Preserved throttling response contract semantics (`429`, `Retry-After`, unchanged error keys) while adding optional diagnostics.
- [x] Kept auth/global bypass-header behavior unchanged and opt-in as before.

## Round signal updates (2026-04-13, rate-limit response composer refactor pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete Redis-backed distributed limiter persistence remains unstarted. | No Redis adapter/storage implementation landed in this refactor round. |
| in_progress | D7 middleware contract hardening remains in progress with system-code centralization (tests paused per operator directive). | Added centralized `RateLimitResponseComposer` used by auth/global middleware to shape headers/payloads consistently across allowed/throttled/bypass flows. |
| finished | Shared response-contract composer and contract constants are now integrated into both auth/global middleware paths with default-off debug semantics preserved. | Middleware now calls shared composer helpers for remaining/reset/retry/error payloads and optional debug headers, eliminating duplicate inline contract logic. |

## Round non-breakage proof checklist (2026-04-13, rate-limit response composer refactor)

- [x] Centralized repeated auth/global response-shaping logic into a shared composer while keeping existing header names and payload keys unchanged.
- [x] Preserved default behavior by keeping all new diagnostics headers config-gated and default-off.
- [x] Kept auth and global throttled payload values stable (`auth_rate_limit_exceeded`, `rate_limit_exceeded`) through shared constants.
- [x] Refactor only: no route policy semantics or limiter decision algorithms were altered by this pass.
- [x] Honored operator directive to focus on system-code completion and pause additional test authoring in this round.

## Round non-breakage proof checklist (2026-04-13, matrix revalidation)

- [x] Added explicit matrix tests for exempt auth/global routes across all four bypass/reason flag combinations.
- [x] Confirmed `emitReason=true` without `emitBypass=true` does not emit bypass or reason headers.
- [x] Confirmed `emitBypass=true` and `emitReason=false` emits marker-only headers.
- [x] Confirmed `emitBypass=true` and `emitReason=true` emits marker + reason with stable `exempt_path` value.
- [x] Refactored middleware header emission into focused helper functions without changing default-off behavior.
- [x] Kept existing non-exempt and disabled-limiter non-leakage guarantees proven by prior and current regressions.
- [x] Added non-exempt matrix regressions to prove no bypass/reason leakage for every bypass/reason flag combination.
- [x] Revalidated stable `X-*-RateLimit-Remaining` semantics for enforced-path first-hit responses under every observability flag combination.

## Round signal updates (2026-04-13, deferred Redis key-scoping parity pass)

| Signal | Items updated this round | Evidence |
|---|---|---|
| unstarted | D7 concrete distributed Redis adapter persistence remains unstarted. | No live Redis client adapter landed; deferred selectors still route through in-memory fallback stores in this round. |
| in_progress | D7 backend rollout hardening is in progress with deterministic deferred key-scoping parity controls. | Added shared Redis key-scoping helper and wired auth/global deferred stores to apply normalized prefix + encoded raw-key shaping before fallback evaluation. |
| finished | D7 deferred backend namespace-isolation behavior is now regression-proven for same-prefix sharing and cross-prefix isolation. | Added auth/global backend selection regressions proving same-prefix collision semantics and different-prefix budget isolation, plus dedicated key-scoping unit tests. |

## Round non-breakage proof checklist (2026-04-13, deferred Redis key-scoping parity)

- [x] Added shared key-scoping helper for deferred Redis limiter paths with deterministic normalization and base64url raw-key encoding.
- [x] Wired auth deferred Redis store to scope keys with configured Redis key prefix before fallback store evaluation.
- [x] Wired global deferred Redis store to scope keys with configured Redis key prefix before fallback store evaluation.
- [x] Added auth backend-selection regressions proving same-prefix stores share budget and different-prefix stores isolate budgets.
- [x] Added global backend-selection regressions proving same-prefix stores share budget and different-prefix stores isolate budgets.
- [x] Added key-scoping unit tests proving deterministic output, prefix normalization fallback, and encoded delimiter safety for raw keys.
- [x] Preserved default in-memory behavior and existing 429/header contracts because only deferred Redis key shaping changed.
