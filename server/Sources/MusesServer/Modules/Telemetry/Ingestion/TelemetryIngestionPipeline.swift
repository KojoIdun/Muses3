import Foundation

struct TelemetryIngestionPipeline {
    private let validationStage: TelemetryValidationStage
    private let enrichmentStage: TelemetryEnrichmentStage

    init(
        validationStage: TelemetryValidationStage = TelemetryValidationStage(),
        enrichmentStage: TelemetryEnrichmentStage = TelemetryEnrichmentStage()
    ) {
        self.validationStage = validationStage
        self.enrichmentStage = enrichmentStage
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
        validationStage.validateEventName(metricName, kind: .performance)
    }

    func enrichError(_ event: IncomingTelemetryEvent) -> IncomingTelemetryEvent {
        enrichmentStage.enrichErrorEvent(event)
    }
}
