import Foundation
import Vapor

struct AlertNotification: Sendable {
    let ruleName: String
    let sourceRuntime: String
    let severity: String
    let destination: String
    let observedCount: Int
    let thresholdCount: Int
    let triggerWindowStart: Date
    let triggerWindowEnd: Date
}

protocol AlertNotificationDelivering: Sendable {
    func deliver(_ notification: AlertNotification) async throws
}

struct NoOpAlertNotificationDeliverer: AlertNotificationDelivering {
    func deliver(_ notification: AlertNotification) async throws {}
}

struct LoggingAlertNotificationDeliverer: AlertNotificationDelivering {
    let logger: Logger

    func deliver(_ notification: AlertNotification) async throws {
        logger.warning(
            "Alert trigger delivered",
            metadata: [
                "rule_name": .string(notification.ruleName),
                "source_runtime": .string(notification.sourceRuntime),
                "severity": .string(notification.severity),
                "destination": .string(notification.destination),
                "observed_count": .string(String(notification.observedCount)),
                "threshold_count": .string(String(notification.thresholdCount)),
                "window_start": .string(notification.triggerWindowStart.ISO8601Format()),
                "window_end": .string(notification.triggerWindowEnd.ISO8601Format())
            ]
        )
    }
}
