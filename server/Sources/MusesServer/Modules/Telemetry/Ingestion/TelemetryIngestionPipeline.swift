import Foundation
import Vapor

struct TelemetryIngestionPipeline {
    struct AttemptMetadata: Sendable {
        let httpStatus: Int?
        let validationResult: String
        let errorCode: String?
        let retryable: Bool
    }

    struct AttemptRecordRequest: Sendable {
        let eventID: UUID?
        let sourceRuntime: String
        let clientCatalogVersion: String?
        let serverCatalogVersion: String
        let catalogVersionStatus: TelemetryCatalogVersionStatus
        let metadata: AttemptMetadata
        let payloadSizeBytes: Int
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

    func recordAttempt(on app: Application, request: AttemptRecordRequest) async {
        await attemptRecordingStage.record(
            on: app,
            request: TelemetryAttemptRecordingStage.RecordRequest(
                eventID: request.eventID,
                sourceRuntime: request.sourceRuntime,
                clientCatalogVersion: request.clientCatalogVersion,
                serverCatalogVersion: request.serverCatalogVersion,
                catalogVersionStatus: request.catalogVersionStatus,
                httpStatus: request.metadata.httpStatus,
                validationResult: request.metadata.validationResult,
                errorCode: request.metadata.errorCode,
                retryable: request.metadata.retryable,
                payloadSizeBytes: request.payloadSizeBytes
            )
        )
    }
}
