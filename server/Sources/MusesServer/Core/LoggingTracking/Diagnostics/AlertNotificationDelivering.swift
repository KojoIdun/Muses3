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

enum AlertNotificationChannel: Equatable {
    case pagerDuty(service: String)
    case slack(channel: String)
    case logOnly
}

struct PagerDutyAlertPayload: Content, Equatable, Sendable {
    let routingKey: String
    let eventAction: String
    let dedupKey: String
    let payload: PagerDutyPayload

    struct PagerDutyPayload: Content, Equatable, Sendable {
        let summary: String
        let source: String
        let severity: String
        let customDetails: [String: String]
    }
}

struct SlackAlertPayload: Content, Equatable, Sendable {
    let text: String
    let channel: String
    let attachments: [SlackAttachment]

    struct SlackAttachment: Content, Equatable, Sendable {
        let color: String
        let title: String
        let fields: [SlackField]
    }

    struct SlackField: Content, Equatable, Sendable {
        let title: String
        let value: String
        let short: Bool
    }
}

struct DestinationRoutingAlertNotificationDeliverer: AlertNotificationDelivering {
    let client: any Client
    let logger: Logger
    let pagerDutyWebhookURL: URI?
    let slackWebhookURL: URI?
    let fallbackDeliverer: any AlertNotificationDelivering

    init(
        client: any Client,
        logger: Logger,
        pagerDutyWebhookURL: URI?,
        slackWebhookURL: URI?,
        fallbackDeliverer: any AlertNotificationDelivering = LoggingAlertNotificationDeliverer(logger: Logger(label: "alerts"))
    ) {
        self.client = client
        self.logger = logger
        self.pagerDutyWebhookURL = pagerDutyWebhookURL
        self.slackWebhookURL = slackWebhookURL
        self.fallbackDeliverer = fallbackDeliverer
    }

    func deliver(_ notification: AlertNotification) async throws {
        switch Self.channel(for: notification.destination) {
        case let .pagerDuty(service):
            guard let pagerDutyWebhookURL else {
                try await fallbackDeliverer.deliver(notification)
                return
            }
            let payload = Self.pagerDutyPayload(for: notification, service: service)
            _ = try await client.post(pagerDutyWebhookURL) { request in
                try request.content.encode(payload)
            }
        case let .slack(channel):
            guard let slackWebhookURL else {
                try await fallbackDeliverer.deliver(notification)
                return
            }
            let payload = Self.slackPayload(for: notification, channel: channel)
            _ = try await client.post(slackWebhookURL) { request in
                try request.content.encode(payload)
            }
        case .logOnly:
            try await fallbackDeliverer.deliver(notification)
        }
    }

    static func channel(for destination: String) -> AlertNotificationChannel {
        if let service = destination.split(separator: ":", maxSplits: 1).dropFirst().first, destination.hasPrefix("pagerduty:") {
            return .pagerDuty(service: String(service))
        }
        if let channel = destination.split(separator: ":", maxSplits: 1).dropFirst().first, destination.hasPrefix("slack:") {
            return .slack(channel: String(channel))
        }
        return .logOnly
    }

    static func pagerDutyPayload(for notification: AlertNotification, service: String) -> PagerDutyAlertPayload {
        PagerDutyAlertPayload(
            routingKey: service,
            eventAction: "trigger",
            dedupKey: "\(notification.ruleName)-\(notification.triggerWindowEnd.timeIntervalSince1970)",
            payload: .init(
                summary: "\(notification.ruleName) observed \(notification.observedCount)/\(notification.thresholdCount)",
                source: notification.sourceRuntime,
                severity: notification.severity,
                customDetails: [
                    "destination": notification.destination,
                    "window_start": notification.triggerWindowStart.ISO8601Format(),
                    "window_end": notification.triggerWindowEnd.ISO8601Format(),
                    "observed_count": String(notification.observedCount),
                    "threshold_count": String(notification.thresholdCount)
                ]
            )
        )
    }

    static func slackPayload(for notification: AlertNotification, channel: String) -> SlackAlertPayload {
        SlackAlertPayload(
            text: "Alert triggered: \(notification.ruleName)",
            channel: channel,
            attachments: [
                .init(
                    color: notification.severity == "critical" ? "danger" : "warning",
                    title: notification.ruleName,
                    fields: [
                        .init(title: "Runtime", value: notification.sourceRuntime, short: true),
                        .init(title: "Observed", value: String(notification.observedCount), short: true),
                        .init(title: "Threshold", value: String(notification.thresholdCount), short: true),
                        .init(title: "Window End", value: notification.triggerWindowEnd.ISO8601Format(), short: false)
                    ]
                )
            ]
        )
    }
}
