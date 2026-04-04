# Architecture audit: frontend layers vs. server modules

## Scope

This audit reviews the current iOS architecture under `Domain`, `Infrastructure`, `PlatformCore`, and `PlatformSystems`, then compares that client-side structure against the server-side module layout.

## Findings

### 1. There are no *implemented* duplicate subsystems across the four client-side architecture folders today

The current codebase does **not** contain two fully implemented copies of the same subsystem split across these four folders.

- `Domain` currently contains a very small amount of executable domain code: `UserID`, `SessionID`, and the `FashionTaxonomyData` taxonomy definitions.
- `Infrastructure` is where the concrete implementation work currently lives, especially for auth networking DTOs and the `VaporAPIClient` endpoint extensions.
- `PlatformCore` is mostly a skeleton right now, with `AppConfig` as the only clearly implemented cross-cutting type.
- `PlatformSystems` is currently a directory skeleton only; its subfolders contain `.gitkeep` placeholders rather than subsystem implementations.

**Conclusion:** there is not a present-day code duplication problem between these four folders. The bigger issue is that the intended layer boundaries exist mostly as directory plans, while implementation is concentrated in `Infrastructure`.

### 2. There is a strong *conceptual overlap risk* between `Infrastructure`, `PlatformCore`, and `PlatformSystems`

Even though the overlap is not yet implemented twice, the folder names show multiple concepts that can easily drift into duplication later if they are not assigned a single owner.

Examples:

- Realtime appears in both `Infrastructure/Realtime` and `PlatformCore/Realtime`.
- Offline queue responsibilities appear in both `Infrastructure/OfflineQueue` and `PlatformCore/Storage/OfflineQueue`, while `PlatformSystems/OfflineQueueRetry` suggests a third home for retry orchestration.
- Security concerns appear in `Infrastructure/Keychain` and auth/network files, while `PlatformCore/Security` and `PlatformSystems/PrivacySecurityRateLimiting` imply overlapping ownership.
- Analytics/logging/tracking concepts are grouped under `PlatformCore/LoggingTracking`, while `PlatformSystems/AnalyticsMetrics` suggests another analytics subsystem boundary.

**Recommended ownership split:**

- `Domain`: app truth, pure rules, identifiers, entities, policies, contracts.
- `Infrastructure`: IO adapters only (HTTP, WebSocket, storage engines, keychain, database, queue persistence).
- `PlatformCore`: reusable cross-cutting primitives used by multiple features (config, app-wide errors, logging, telemetry primitives, shared security utilities).
- `PlatformSystems`: orchestration systems that coordinate multiple layers or features (recommendation pipeline, moderation pipeline, search indexing flow, background job coordination, retry policy orchestration).

With that split, a WebSocket transport belongs in `Infrastructure`, while a realtime event fanout/coordinator belongs in `PlatformSystems`, and a neutral realtime protocol or event primitive can live in `PlatformCore`.

### 3. The original architecture notes already describe this same separation

The project notes explicitly describe the intended responsibility split as:

- `Domain` = truth.
- `Infrastructure` = implementation / IO.
- `PlatformSystems` = cross-cutting orchestration.

That intent is still sound, but the current directory tree has not yet fully realized it in concrete code.

### 4. Server-side structure broadly matches the frontend feature map on paper

The server is organized into feature modules such as:

- `Auth`
- `Explore`
- `Feed`
- `Groups`
- `Messaging`
- `Moderation`
- `Moodboard`
- `Notifications`
- `Profiles`
- `Search`
- `Settings`
- `Commerce`
- `Leaderboard`

That broadly matches the iOS feature organization, which also has feature areas for authentication, explore, feed, groups, messaging, moodboards, notifications, profiles, recommendations/search-discovery, settings, commerce, and leaderboard-related functionality.

**Conclusion:** at the directory-design level, the server and frontend are moving toward the same product surface.

### 5. In a real social media app, both `PlatformCore` and `PlatformSystems` absolutely need backend counterparts

Yes — this is an important clarification.

For the kind of social media app this repository is aiming toward, most of the concerns implied by `PlatformCore` and `PlatformSystems` are **not** client-only concerns. They usually exist on both sides of the stack, but with different responsibilities.

Typical examples:

- Client `PlatformCore/LoggingTracking` maps to backend logging, analytics ingestion, diagnostics, audit trails, and observability pipelines.
- Client `PlatformCore/Security` maps to backend auth hardening, abuse detection, policy enforcement, secret handling, transport security, and moderation/safety infrastructure.
- Client `PlatformCore/Realtime` maps to backend websocket gateways, presence tracking, fanout, delivery guarantees, and event broadcasting.
- Client `PlatformSystems/RecommendationEngine` maps to backend ranking, candidate generation, feature computation, and batch/online recommendation pipelines.
- Client `PlatformSystems/SearchIndexing` maps to backend indexing, ranking, query processing, and search freshness jobs.
- Client `PlatformSystems/BackgroundJobs` maps to backend queues, workers, schedulers, retries, and pipeline orchestration.
- Client `PlatformSystems/Moderation` maps to backend trust-and-safety systems, review queues, enforcement actions, and risk scoring.

So the better rule is **not** “PlatformCore/PlatformSystems should stay on the client.”
The better rule is:

- the client may have app-side counterparts for these concerns,
- the server should have backend-side counterparts for them too,
- but they should not be duplicated *within the same runtime* without a clear ownership boundary.

In other words, it is normal for a serious social app to have both:

- client-side platform primitives/systems, and
- server-side platform primitives/systems.

What needs to stay clean is the responsibility split **inside** each codebase.

### 6. But the runtime server bootstrap still does *not* yet match the frontend architecture

This is the biggest concrete mismatch today.

Even though the server contains many modules on disk, the route bootstrap currently registers only `AuthController` in `routes.swift`.

That means the frontend architecture is significantly broader than the server API surface actually exposed at runtime.

So the answer to “does the server match the frontend architecture?” is:

- **Structurally on disk:** mostly yes.
- **As a long-term system design direction:** yes, it should, including backend counterparts for platform concerns.
- **Operationally at runtime today:** no, not yet.

The server bootstrap also has an empty `registerServices.swift`, which reinforces that the module graph is not fully wired together yet.

### 7. Auth is the one area where client/server alignment is already fairly good

The iOS login client posts to `POST /auth/login` and uses DTOs that explicitly say they must mirror the backend contract.

On the server side, `LoginRequestDTO` and `LoginResponseDTO` document the same contract, and `AuthController` exposes matching auth endpoints for login, verification, resend, and the multi-step signup flow.

So auth is the clearest example where frontend and backend architecture already line up in both shape and transport contract.

## Recommendations

### Immediate cleanup

1. **Do not move implemented code out of `Infrastructure` just to fill folders.**
   Right now that would create artificial duplication rather than fixing it.
2. **Treat `PlatformSystems` as orchestration only.**
   Do not place transport clients, DTOs, or persistence adapters there.
3. **Keep `PlatformCore` limited to reusable primitives.**
   If a type depends heavily on HTTP, WebSocket, SQL, keychain, or other concrete IO, it should stay in `Infrastructure`.
4. **Document a single owner for each overlapping concept** before more code lands in those folders.

### Suggested ownership decisions for the current overlaps

- `Infrastructure/Realtime` owns concrete socket clients.
- `PlatformCore/Realtime` should only own protocol/event abstractions if they are truly shared.
- `Infrastructure/OfflineQueue` owns persistence and replay storage.
- `PlatformSystems/OfflineQueueRetry` owns retry scheduling / orchestration policy.
- `Infrastructure/Keychain` owns secure token storage.
- `PlatformCore/Security` owns reusable validation/redaction/policy helpers.
- `PlatformCore/LoggingTracking` owns common telemetry primitives.
- `PlatformSystems/AnalyticsMetrics` should only exist if it coordinates feature-level analytics flows rather than duplicating telemetry models.

### Server alignment work needed next

1. Register route collections for non-auth server modules so the backend runtime matches the frontend feature tree.
2. Populate `registerServices.swift` so shared services are assembled in one place.
3. Add a server-side architecture note that maps server modules directly to frontend features.
4. Decide whether recommendations, moderation, search indexing, and realtime orchestration belong as true backend platform systems or just feature services.

## Final assessment

- There is **not** a concrete duplicate-subsystem implementation problem across `Domain`, `Infrastructure`, `PlatformCore`, and `PlatformSystems` today.
- There **is** a naming/boundary problem that could easily create duplication later if ownership is not formalized now.
- In a real social media product, `PlatformCore` and `PlatformSystems` should exist as backend counterparts too; the key is clear ownership inside each runtime rather than forcing those concerns onto only one side of the stack.
- The server **conceptually** matches the frontend architecture much better than it **actually runs** today, because only auth routes are wired into the bootstrap.
