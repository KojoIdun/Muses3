import Foundation
import Vapor

struct TelemetryIngestionPipeline {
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
        validationStage.validateEventName(event.name, kind: .event)
    }

    func validateError(_ event: IncomingTelemetryEvent) -> TelemetryValidationStage.Failure? {
        if let eventFailure = validationStage.validateEventName(event.name, kind: .error) {
            return eventFailure
        }
        return validationStage.validateErrorCode(event.payload["error_code"])
    }

    func validatePerformanceMetricName(_ metricName: String) -> TelemetryValidationStage.Failure? {
        validationStage.validatePerformanceMetricName(metricName)
    }

    func validatePerformanceMetric(_ metric: PerformanceMetric) -> TelemetryValidationStage.Failure? {
        validationStage.validatePerformanceMetricName(metric.name)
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
        await attemptRecordingStage.record(
            on: app,
            eventID: eventID,
            sourceRuntime: sourceRuntime,
            clientCatalogVersion: clientCatalogVersion,
            serverCatalogVersion: serverCatalogVersion,
            catalogVersionStatus: catalogVersionStatus,
            httpStatus: httpStatus,
            validationResult: validationResult,
            errorCode: errorCode,
            retryable: retryable,
            payloadSizeBytes: payloadSizeBytes
        )
    }
}
