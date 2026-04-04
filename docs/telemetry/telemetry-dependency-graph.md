# Telemetry framework dependency graph (full stack)

This graph captures the telemetry framework end-to-end and includes the front-end auth signup files that both:
1) emit user-visible-error telemetry, and
2) render user-visible error text.

## Graph

```mermaid
graph TD
  subgraph FE_Auth_Error_Path[iOS front-end error path]
    A1[ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift]
    A2[ios-app/Muses3/Features/Authentication/AuthenticationFeatureTelemetry.swift]
    A3[ios-app/Muses3/PlatformCore/LoggingTracking/InfrastructureTelemetry.swift]
    A4[ios-app/Muses3/Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift]
  end

  subgraph FE_Feature_Wrappers[iOS feature telemetry wrappers]
    B1[ios-app/Muses3/Features/SharedFeatureTelemetry.swift]
    B2[ios-app/Muses3/Features/Feed/FeedFeatureTelemetry.swift]
    B3[ios-app/Muses3/Features/Explore/ExploreFeatureTelemetry.swift]
    B4[ios-app/Muses3/Features/Messaging/MessagingFeatureTelemetry.swift]
    B5[ios-app/Muses3/Features/Commerce/CommerceFeatureTelemetry.swift]
  end

  subgraph FE_PlatformCore[iOS PlatformCore logging + tracking]
    C1[ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift]
    C2[ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityLifecycleCoordinator.swift]
    C3[ios-app/Muses3/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift]
    C4[ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/ObservabilityCatalog.swift]
    C5[ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/GeneratedObservabilityCatalog.swift]
    C6[ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/TelemetryContracts.swift]
    C7[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift]
    C8[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEvent.swift]
    C9[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsPayload.swift]
    C10[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsContext.swift]
    C11[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsSamplingPolicy.swift]
    C12[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift]
    C13[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/TelemetryFlushScheduler.swift]
    C14[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift]
    C15[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/TelemetryBatchDelivering.swift]
    C16[ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/TelemetryDeliveryConfiguration.swift]
    C17[ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift]
    C18[ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift]
    C19[ios-app/Muses3/PlatformCore/LoggingTracking/Diagnostics/DiagnosticsCenter.swift]
    C20[ios-app/Muses3/PlatformCore/LoggingTracking/Diagnostics/RequestAudit.swift]
    C21[ios-app/Muses3/PlatformCore/LoggingTracking/Logging/AppLogger.swift]
  end

  subgraph FE_App_Wiring[iOS app integration points]
    D1[ios-app/Muses3/Application/DependencyInjection/DependencyContainer.swift]
    D2[ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift]
    D3[ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueTelemetry.swift]
    D4[ios-app/Muses3/Infrastructure/Realtime/RealtimeTelemetryClient.swift]
  end

  subgraph Catalog_And_Tooling[Catalog + observability tooling]
    E1[observability/catalog/telemetry-catalog.schema.json]
    E2[tools/observability/generate_telemetry_catalogs.py]
    E3[tools/observability/check_catalog_parity.py]
  end

  subgraph BE_Telemetry_Server[Server telemetry ingress + services]
    F1[server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift]
    F2[server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressSupport.swift]
    F3[server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressRuntimeClassifier.swift]
    F4[server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressPayloadContext.swift]
    F5[server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryOperationsRouteSupport.swift]
    F6[server/Sources/MusesServer/Modules/Telemetry/Ingestion/TelemetryIngestionPipeline.swift]
    F7[server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryValidationStage.swift]
    F8[server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryEnrichmentStage.swift]
    F9[server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryPersistenceStage.swift]
    F10[server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryAttemptRecordingStage.swift]
    F11[server/Sources/MusesServer/Core/LoggingTracking/Tracking/AnalyticsCollector.swift]
    F12[server/Sources/MusesServer/Core/LoggingTracking/Tracking/EventWriter.swift]
    F13[server/Sources/MusesServer/Core/LoggingTracking/Tracking/AnalyticsEvent.swift]
    F14[server/Sources/MusesServer/Core/LoggingTracking/Tracking/SamplingPolicy.swift]
    F15[server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryCatalog.swift]
    F16[server/Sources/MusesServer/Core/LoggingTracking/Contracts/GeneratedTelemetryCatalog.swift]
    F17[server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryContracts.swift]
    F18[server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryOperationsSummary.swift]
    F19[server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryEventRecord.swift]
    F20[server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryIngestionAttemptRecord.swift]
    F21[server/Sources/MusesServer/Core/LoggingTracking/Services/DatabaseTelemetryIngestionAttemptWriter.swift]
    F22[server/Sources/MusesServer/Core/Extensions/Application+Services.swift]
  end

  %% Front-end error emission and rendering
  A1 -->|emits auth events| A2
  A2 -->|tracks events| A3
  A4 -->|renders presenter.errorMessage| A1

  %% Feature wrappers to core telemetry
  B2 --> B1
  B3 --> B1
  B4 --> B1
  B5 --> B1
  B1 --> A3

  %% Contracts and platform pipeline
  A2 --> C4
  B1 --> C4
  C4 --> C5
  A3 --> C7
  A3 --> C19
  C1 --> C7
  C1 --> C19
  C1 --> C21
  C1 --> C2
  C2 --> C3
  C2 --> C13
  C3 --> C5
  C7 --> C8
  C7 --> C10
  C7 --> C11
  C7 --> C12
  C7 --> C17
  C13 --> C7
  C7 --> C14
  C14 --> C15
  C14 --> C16
  C17 --> C18
  C20 --> A3

  %% App wiring
  D1 --> C1
  D1 --> A3
  D2 --> A3
  D3 --> A3
  D4 --> A3

  %% Tooling/codegen
  E1 --> E2
  E2 --> C5
  E2 --> F16
  E1 --> E3

  %% Client/server contract alignment and transport
  C14 -->|POST /telemetry/events/batch| F1
  C3 -->|GET /telemetry/catalog| F1
  C5 -->|catalog parity| F16

  %% Server ingestion internals
  F1 --> F2
  F1 --> F3
  F1 --> F4
  F1 --> F5
  F1 --> F6
  F1 --> F15
  F15 --> F16
  F6 --> F7
  F6 --> F8
  F6 --> F9
  F6 --> F10
  F9 --> F11
  F11 --> F12
  F11 --> F13
  F11 --> F14
  F12 --> F19
  F10 --> F21
  F21 --> F20
  F22 --> F11
  F22 --> F21
  F1 --> F18
  F17 --> F1
```

## Included front-end user-visible error files

- `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift`
  - Emits `presenterUserVisibleErrorShown(...)` via `AuthenticationFeatureTelemetry` whenever the signup presenter chooses to display an error.
- `ios-app/Muses3/Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift`
  - Displays `presenter.errorMessage` to the user, representing the UI endpoint for these user-visible failures.

## Notes

- This graph is intentionally file-level (not just module-level) so implementation ownership and impact analysis can be done quickly for catalog changes.
- `GeneratedObservabilityCatalog.swift` and `GeneratedTelemetryCatalog.swift` are generated from `observability/catalog/telemetry-catalog.schema.json` through the observability tooling scripts.
