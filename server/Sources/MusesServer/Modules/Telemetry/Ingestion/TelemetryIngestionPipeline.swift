import Foundation
import Vapor

struct TelemetryIngestionPipeline {
    struct AttemptMetadata: Sendable {
        let httpStatus: Int?
        let validationResult: String
        let errorCode: String?
        let retryable: Bool
    }

    private let validationStage: TelemetryValidationStage
    private let enrichmentStage: TelemetryEnrichmentStage
    private let persistenceStage: TelemetryPersistenceStage
    private let attemptRecordingStage: TelemetryAttemptRecordingStage

    init(
        validationStage: TelemetryValidationStage = TelemetryValidationStage(),
        enrichmentStage: TelemetryEnrichmentStage = TelemetryEnrichmentStage(),
        persistenceStage: TelemetryPersistenceStage = TelemetryPersistenceStage(),
        attemptRecordingStage: TelemetryAttemptRecordingStage = TelemetryAttemptRecordingStage()
    ) {
        self.validationStage = validationStage
        self.enrichmentStage = enrichmentStage
        self.persistenceStage = persistenceStage
        self.attemptRecordingStage = attemptRecordingStage
    }

    func validateEvent(_ event: IncomingTelemetryEvent) -> TelemetryValidationStage.Failure? {
        validationStage.validateEvent(event)
    }

    func validateError(_ event: IncomingTelemetryEvent) -> TelemetryValidationStage.Failure? {
        validationStage.validateError(event)
    }

    func validatePerformanceMetricName(_ metricName: String) -> TelemetryValidationStage.Failure? {
        validationStage.validatePerformanceMetricName(metricName)
    }

    func validatePerformanceMetric(_ metric: PerformanceMetric) -> TelemetryValidationStage.Failure? {
        validationStage.validatePerformanceMetric(metric)
    }

    func enrichError(_ event: IncomingTelemetryEvent) -> IncomingTelemetryEvent {
        enrichmentStage.enrichErrorEvent(event)
    }

    func ingest(_ event: AnalyticsEvent, on app: Application) async throws {
        try await persistenceStage.ingest(event, on: app)
    }

    func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        serverCatalogVersion: String,
        catalogVersionStatus: TelemetryCatalogVersionStatus,
        httpStatus: Int?,
        validationResult: String,
        errorCode: String?,
        retryable: Bool,
        payloadSizeBytes: Int
    ) async {
        await recordAttempt(
            on: app,
            eventID: eventID,
            sourceRuntime: sourceRuntime,
            clientCatalogVersion: clientCatalogVersion,
            serverCatalogVersion: serverCatalogVersion,
            catalogVersionStatus: catalogVersionStatus,
            metadata: AttemptMetadata(
                httpStatus: httpStatus,
                validationResult: validationResult,
                errorCode: errorCode,
                retryable: retryable
            ),
            payloadSizeBytes: payloadSizeBytes
        )
    }

    func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        serverCatalogVersion: String,
        catalogVersionStatus: TelemetryCatalogVersionStatus,
        metadata: AttemptMetadata,
        payloadSizeBytes: Int
    ) async {
        await attemptRecordingStage.record(
            on: app,
            eventID: eventID,
            sourceRuntime: sourceRuntime,
            clientCatalogVersion: clientCatalogVersion,
            serverCatalogVersion: serverCatalogVersion,
            catalogVersionStatus: catalogVersionStatus,
            httpStatus: metadata.httpStatus,
            validationResult: metadata.validationResult,
            errorCode: metadata.errorCode,
            retryable: metadata.retryable,
            payloadSizeBytes: payloadSizeBytes
        )
    }
}
