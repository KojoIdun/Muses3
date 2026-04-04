# Telemetry framework map (front end + backend)

## End-to-end data flow
1. iOS features emit events through `SharedFeatureTelemetry` wrappers (feature-specific namespaces) into `InfrastructureTelemetry.track(...)`.
2. `InfrastructureTelemetry` builds `AnalyticsEvent` objects and sends them to `AnalyticsEngine`, while also writing breadcrumbs to `DiagnosticsCenter`.
3. `AnalyticsEngine` validates event names against `ObservabilityCatalog`, applies privacy filtering + sampling, and persists envelopes to the local telemetry outbox.
4. Flush cycles read outbox batches and send them via `HTTPTelemetryBatchDeliverer` to `POST /telemetry/events/batch`.
5. Server `TelemetryController` validates names/codes using `TelemetryCatalog`, ingests with `TelemetryIngestionService`, writes to `TelemetryEventRecord`, and stores ingestion attempt metadata in `TelemetryIngestionAttemptRecord`.

## Front-end telemetry framework (iOS)

### Composition root + lifecycle
- `ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift`
  - **Does:** Composes logger, analytics engine, diagnostics center, error reporter, catalog verifier, lifecycle coordinator (`live(...)`).
  - **Depends on:** `ClientLocalPersistenceStores`, log destinations, `AnalyticsEngine`, `DiagnosticsCenter`, `ErrorReporter`, `HTTPTelemetryCatalogVerifier`.
  - **Depended on by:** `DependencyContainer` and then app-root services.
- `ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityLifecycleCoordinator.swift`
  - **Does:** Starts analytics flush scheduler, emits app foreground/background events, verifies catalog version, and syncs pending telemetry/error uploads.
  - **Depends on:** `AnalyticsEngine`, `DiagnosticsCenter`, `ErrorReporter`, `TelemetryCatalogVerifying`.
  - **Depended on by:** `ObservabilityCenter` and app lifecycle hooks.

### Event authoring + dispatch
- `ios-app/Muses3/PlatformCore/LoggingTracking/InfrastructureTelemetry.swift`
  - **Does:** Unified app API for emitting telemetry and request audits; converts app calls into `AnalyticsEvent`.
  - **Depends on:** `AnalyticsEngine`, `DiagnosticsCenter`, `ObservabilityCatalog`.
  - **Depended on by:** Feature telemetry wrappers, session manager, router, realtime/offline queue/network clients.
- `ios-app/Muses3/Features/SharedFeatureTelemetry.swift`
  - **Does:** Presenter/interactor telemetry template used by feature modules.
  - **Depends on:** `InfrastructureTelemetry`, feature area + namespace strings.
  - **Depended on by:** `FeedFeatureTelemetry`, `MessagingFeatureTelemetry`, `ExploreFeatureTelemetry`, `CommerceFeatureTelemetry`, etc.
- `ios-app/Muses3/Features/*/*FeatureTelemetry.swift`
  - **Does:** Binds feature-specific catalog constants to `SharedFeatureTelemetry`.
  - **Depends on:** `ObservabilityCatalog.<Feature>` constants + `SharedFeatureTelemetry`.
  - **Depended on by:** Feature presenters/interactors/views.

### Validation/catalog + delivery
- `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/ObservabilityCatalog.swift`
  - **Does:** Typealias bridge to generated iOS catalog definitions.
  - **Depends on:** `GeneratedObservabilityCatalog.swift` (generated from schema tooling).
  - **Depended on by:** Telemetry emitters, lifecycle verification, HTTP delivery metadata.
- `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/GeneratedObservabilityCatalog.swift`
  - **Does:** Generated iOS event/error contract constants and catalog metadata.
  - **Depends on:** Foundation only.
  - **Depended on by:** `ObservabilityCatalog` alias and all iOS telemetry call sites.
- `ios-app/Muses3/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift`
  - **Does:** GET `/telemetry/catalog` and compares remote catalog version to local version.
  - **Depends on:** `URLSession`, `NetworkEnvironment`.
  - **Depended on by:** `ObservabilityLifecycleCoordinator`.
- `ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift`
  - **Does:** In-process telemetry pipeline (catalog gate, privacy gate, sampling, outbox queueing, flush/retry).
  - **Depends on:** privacy filter, sampling policy, outbox store, batch deliverer, diagnostics/logger.
  - **Depended on by:** `InfrastructureTelemetry`, lifecycle coordinator.
- `ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift`
  - **Does:** Encodes telemetry batch payload and posts to `/telemetry/events/batch`; decodes partial success.
  - **Depends on:** `URLSession`, `NetworkEnvironment`, catalog version metadata.
  - **Depended on by:** `AnalyticsEngine`.

### Local persistence + diagnostics/logging
- `ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift`
  - **Does:** Provides concrete local stores (telemetry outbox, breadcrumbs, snapshots, retry queue, crash staging).
  - **Depends on:** `LocalDatabaseEngine`, retention policy structs, store protocols.
  - **Depended on by:** `ObservabilityCenter.live(...)`.
- `ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift`
  - **Does:** Shared record models + protocols (`TelemetryOutboxStoring`, breadcrumb/snapshot stores).
  - **Depends on:** Foundation Codable/Sendable primitives.
  - **Depended on by:** storage implementations, analytics/logging modules.
- `ios-app/Muses3/PlatformCore/LoggingTracking/Diagnostics/DiagnosticsCenter.swift`
  - **Does:** Captures redacted breadcrumbs, state transitions, and request audits.
  - **Depends on:** breadcrumb/snapshot stores + `SecretRedactor` + optional logger/overlay.
  - **Depended on by:** `InfrastructureTelemetry`, lifecycle coordinator, request pipeline.
- `ios-app/Muses3/PlatformCore/LoggingTracking/Logging/LogDestination.swift`
  - **Does:** Console + outbox-backed log destinations; converts log events to telemetry envelopes.
  - **Depends on:** `RedactedLogFormatter`, outbox store.
  - **Depended on by:** `AppLogger`, composed in `ObservabilityCenter.live(...)`.

### Integration points (who wires telemetry into app features)
- `ios-app/Muses3/Application/DependencyInjection/DependencyContainer.swift`
  - Creates `ObservabilityCenter.live(...)` by default.
- `ios-app/Muses3/Application/AppRoot/AppRootState.swift`
  - Constructs one shared `InfrastructureTelemetry` from `ObservabilityCenter` and injects it into API client/coordinator/modules.
- `ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift`
  - Keeps `InfrastructureTelemetry` as a first-class dependency so network requests can emit telemetry.
- `ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueTelemetry.swift`
  - Uses cataloged offline-queue events with classified failures.

## Backend telemetry framework (server)

### HTTP ingress + validation + enrichment
- `server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift`
  - **Does:** Exposes telemetry ingress routes (`/telemetry/events`, `/telemetry/events/batch`, `/telemetry/errors`, `/telemetry/performance`) and operations/reporting routes.
  - **Depends on:** `TelemetryCatalog`, `TelemetryIngestionPipeline` + stage adapters, telemetry operations reporter, ingestion-attempt writer, enrichment helpers.
  - **Depended on by:** Client batch deliverers and operational dashboards.
- `server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressSupport.swift`
  - **Does:** Converts incoming payload to internal `AnalyticsEvent`; infers runtime, fingerprints errors, enriches ownership/runbook metadata, detects crash/snapshot payloads.
  - **Depends on:** `TriageFingerprinting` + event payload conventions.
  - **Depended on by:** `TelemetryController` ingestion paths.
- `server/Sources/MusesServer/Modules/Telemetry/Ingestion/TelemetryIngestionPipeline.swift`
  - **Does:** Composes validation/enrichment/persistence/attempt-recording ingestion stages and provides thin pipeline APIs to controllers.
  - **Depends on:** stage structs in `Modules/Telemetry/Ingestion/Stages`.
  - **Depended on by:** `TelemetryController`.
- `server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryCatalog.swift`
  - **Does:** Wrapper around generated server catalog definitions, plus server-specific helpers.
  - **Depends on:** `GeneratedTelemetryCatalog.swift`.
  - **Depended on by:** Ingestion validators and `/telemetry/catalog` response.

### Service layer + writers + app wiring
- `server/Sources/MusesServer/Core/LoggingTracking/Tracking/AnalyticsCollector.swift`
  - **Does:** `TelemetryIngestionService` applies sampling and delegates event persistence to `EventWriter`.
- `server/Sources/MusesServer/Core/LoggingTracking/Tracking/EventWriter.swift`
  - **Does:** Persistence contract for ingested analytics events.
- `server/Sources/MusesServer/Core/LoggingTracking/Services/DatabaseEventWriter.swift`
  - **Does:** Persists ingested telemetry into `telemetry_event_stream` via `TelemetryEventRecord`.
- `server/Sources/MusesServer/Bootstrap/registerServices.swift`
  - **Does:** Registers concrete telemetry writers/reporters/deliverers in app container.
- `server/Sources/MusesServer/Core/Extensions/Application+Services.swift`
  - **Does:** `Application` storage keys/computed properties for telemetry services and writers (with no-op fallbacks).

### Persistence schema objects used by telemetry
- `server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryEventRecord.swift`
  - Main event-stream DB model used by `DatabaseEventWriter`.
- `server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryIngestionAttemptRecord.swift`
  - DB model for attempt-level outcomes (accepted/rejected/failed + catalog version status + payload size).
- `server/Sources/MusesServer/Core/LoggingTracking/Services/DatabaseTelemetryIngestionAttemptWriter.swift`
  - Writer that stores ingestion attempt records used by operations summaries/health dashboards.

### Operations/diagnostics contract surface
- `server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryOperationsSummary.swift`
  - DTOs returned by telemetry operations endpoints (health, alerting, fingerprints, incidents, audit logs, traces, crash reports, etc.).
  - These types are depended on by `TelemetryController` operations routes and any UI consuming those APIs.

## Cross-system dependencies (front end ↔ backend)
- Shared contract shape: both sides model telemetry envelopes with event name, timestamps, metadata, severity, correlation IDs.
- Shared governance: iOS `ObservabilityCatalog` and server `TelemetryCatalog` are kept in parity and compared via catalog version (`GET /telemetry/catalog`).
- Transport: iOS batch deliverer sends to server telemetry endpoints; server returns delivered/failed IDs enabling client-side retry bookkeeping.

## Gap analysis versus `implementationplan.txt`

The implementation plan phases are directionally correct, but several items are now outdated because they are already implemented in code.

### Already implemented (plan says missing/outdated)
- Client outbox upload is implemented: `AnalyticsEngine.flush(...)` calls a batch deliverer and persists success/failure (`markDelivered`, `recordDeliveryFailure`).
- HTTP telemetry delivery client exists: `HTTPTelemetryBatchDeliverer` posts batches to `/telemetry/events/batch` and supports multi-status response handling.
- Server ingestion validation exists at route layer: `TelemetryController` validates event names and (for error ingestion) error codes against `TelemetryCatalog`.
- Ingestion attempt persistence exists: `TelemetryController.recordAttempt(...)` writes telemetry ingestion attempts through `TelemetryIngestionAttemptWriter`.
- Rich operations endpoints exist for release-health, alerts, fingerprints, incidents, traces, crash reports, and other observability views.

### Still missing or only partially complete (per the plan)
- The docs/plan alignment task remains incomplete: plan and framework docs still need a single authoritative status matrix with explicit “implemented vs partial vs missing”.
- Canonical envelope unification is partial: server ingress still centers on `IncomingTelemetryEvent` instead of accepting the full structured envelope family end-to-end.
- Catalog/type safety is partial: many feature/infrastructure callsites still pass raw event-name strings instead of fully typed registries everywhere.
- Canonical ingestion layering is partial: enrichment/validation logic is still concentrated in `TelemetryController` helpers rather than a dedicated, reusable ingestion pipeline service.
- Migration strategy is unresolved: both incremental migrations and the large `CreateObservabilityErrorPlatformSchema` path exist, but one canonical rollout path is not clearly declared.
- Feature rollout depth is uneven: auth/platform slices are ahead, while some product pipelines need broader telemetry depth and stricter canonical naming enforcement.

### Practical “what’s missing next” from the original plan
1. Publish a single source-of-truth rollout matrix in docs (implemented / partial / missing) and reconcile contradictory statements.
2. Finish typed catalog enforcement across client/server callsites (remove remaining raw string event names/error codes).
3. Move validation + enrichment + dedupe into a dedicated server ingestion layer (keep controller thin).
4. Choose and document the production migration path for the advanced observability schema.
5. Finish feature-by-feature canonical telemetry expansion with at least one fully validated vertical slice as the definition-of-done reference.
