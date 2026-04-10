# Auth Implementation Checklist (Dependency-Ordered)

Signal states: `unstarted` | `in_progress` | `finished`

## Phase 0 — Threat controls first

| Order | File | Action | Why dependency order matters | Status |
|---|---|---|---|---|
| 1 | `AUTH_IMPLEMENTATION_CHECKLIST.md` | create | Tracks execution order + state transitions for every round. | finished |
| 2 | `server/Sources/MusesServer/Middleware/JWTMiddleware.swift` | edit | Remove unsafe external actor spoofing path before adding new auth surfaces. | finished |
| 3 | `server/Sources/MusesServer/Bootstrap/configure.swift` | edit | Ensure middleware chain does not reintroduce spoofable auth context. | finished |
| 4 | `server/Tests/MusesServerTests/SOC2/AuthenticatedActorMiddlewareTests.swift` | create | Proves public requests cannot authenticate via untrusted headers. | in_progress |

## Phase 1 — JWT + refresh core

| Order | File | Action | Why dependency order matters | Status |
|---|---|---|---|---|
| 5 | `server/Sources/MusesServer/Core/Security/JWTManager.swift` | edit | JWT issue/verify is needed before route protection can depend on it. | unstarted |
| 6 | `server/Sources/MusesServer/Middleware/AuthGuardMiddleware.swift` | edit | Guard enforcement depends on trusted auth context from JWT middleware. | unstarted |
| 7 | `server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift` | edit | New refresh/logout routes depend on JWT + guard foundations. | unstarted |
| 8 | `server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift` | edit | Refresh/logout rotation semantics implemented in service layer. | unstarted |

## Phase 2+ — Client cutover and resiliency

| Order | File | Action | Why dependency order matters | Status |
|---|---|---|---|---|
| 9 | `ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift` | edit | Lifecycle orchestration should only start once server auth contract exists. | unstarted |
| 10 | `ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift` | edit | Centralized 401 handling depends on refresh endpoint availability. | unstarted |
| 11 | `ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift` | edit | Replay policy depends on stable auth state and refresh behavior. | unstarted |
