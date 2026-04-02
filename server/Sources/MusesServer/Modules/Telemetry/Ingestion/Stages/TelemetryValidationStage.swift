import Foundation
import Vapor

struct TelemetryValidationStage {
    struct Failure: Sendable {
        let reason: String
        let status: HTTPStatus
        let validationResult: String
        let errorCode: String?
        let retryable: Bool
    }

    func validateEvent(_ event: IncomingTelemetryEvent) -> Failure? {
        validateCatalogedEventName(event.name)
    }

    func validateError(_ event: IncomingTelemetryEvent) -> Failure? {
        if let eventFailure = validateCatalogedEventName(event.name) {
            return eventFailure
        }
        return validateErrorCode(event.payload["error_code"])
    }

    func validatePerformanceMetric(_ metric: PerformanceMetric) -> Failure? {
        validatePerformanceMetricName(metric.name)
    }

    func validateCatalogedEventName(_ eventName: String) -> Failure? {
        guard TelemetryCatalog.contains(eventName: eventName) else {
            return Failure(
                reason: "Uncataloged telemetry event: \(eventName)",
                status: .unprocessableEntity,
                validationResult: TelemetryValidationResultCode.rejectedUncatalogedEventName,
                errorCode: nil,
                retryable: false
            )
        }
        return nil
    }

    func validatePerformanceMetricName(_ metricName: String) -> Failure? {
        guard TelemetryCatalog.contains(eventName: metricName) else {
            return Failure(
                reason: "Uncataloged telemetry metric: \(metricName)",
                status: .unprocessableEntity,
                validationResult: TelemetryValidationResultCode.rejectedUncatalogedMetricName,
                errorCode: nil,
                retryable: false
            )
        }
        return nil
    }

    func validateErrorCode(_ errorCode: String?) -> Failure? {
        guard let errorCode else { return nil }
        guard TelemetryCatalog.contains(errorCode: errorCode) else {
            return Failure(
                reason: "Uncataloged telemetry error code: \(errorCode)",
                status: .unprocessableEntity,
                validationResult: TelemetryValidationResultCode.rejectedUncatalogedErrorCode,
                errorCode: errorCode,
                retryable: false
            )
        }
        return nil
    }
}
