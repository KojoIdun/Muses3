import Foundation
import Vapor

struct TelemetryValidationStage {
    enum Kind: String {
        case event
        case error
    }

    struct Failure: Sendable {
        let reason: String
        let status: HTTPStatus
        let validationResult: String
        let errorCode: String?
        let retryable: Bool
    }

    func validateEventName(_ eventName: String, kind: Kind) -> Failure? {
        guard TelemetryCatalog.contains(eventName: eventName) else {
            return Failure(
                reason: "Uncataloged telemetry event: \(eventName)",
                status: .unprocessableEntity,
                validationResult: "rejected_uncataloged_event_name",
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
                validationResult: "rejected_uncataloged_metric_name",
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
                validationResult: "rejected_uncataloged_error_code",
                errorCode: errorCode,
                retryable: false
            )
        }
        return nil
    }
}
