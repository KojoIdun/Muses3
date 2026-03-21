import XCTest
@testable import MusesServer

final class AlertNotificationDelivererTests: XCTestCase {
    func testDestinationChannelParsingRecognizesKnownPrefixes() {
        XCTAssertEqual(
            DestinationRoutingAlertNotificationDeliverer.channel(for: "pagerduty:commerce"),
            .pagerDuty(service: "commerce")
        )
        XCTAssertEqual(
            DestinationRoutingAlertNotificationDeliverer.channel(for: "slack:search-ops"),
            .slack(channel: "search-ops")
        )
        XCTAssertEqual(
            DestinationRoutingAlertNotificationDeliverer.channel(for: "email:ops@example.com"),
            .logOnly
        )
    }

    func testPagerDutyPayloadUsesRuleContext() {
        let notification = AlertNotification(
            ruleName: "payment failure spikes",
            sourceRuntime: "dependency",
            severity: "critical",
            destination: "pagerduty:commerce",
            observedCount: 24,
            thresholdCount: 20,
            triggerWindowStart: Date(timeIntervalSince1970: 1_710_199_100),
            triggerWindowEnd: Date(timeIntervalSince1970: 1_710_200_000)
        )

        let payload = DestinationRoutingAlertNotificationDeliverer.pagerDutyPayload(for: notification, service: "commerce")
        XCTAssertEqual(payload.routingKey, "commerce")
        XCTAssertEqual(payload.eventAction, "trigger")
        XCTAssertEqual(payload.payload.source, "dependency")
        XCTAssertEqual(payload.payload.severity, "critical")
        XCTAssertEqual(payload.payload.customDetails["observed_count"], "24")
    }

    func testSlackPayloadUsesChannelAndAlertFields() {
        let notification = AlertNotification(
            ruleName: "auth failure spikes",
            sourceRuntime: "api",
            severity: "error",
            destination: "slack:identity-ops",
            observedCount: 5,
            thresholdCount: 25,
            triggerWindowStart: Date(timeIntervalSince1970: 1_710_199_100),
            triggerWindowEnd: Date(timeIntervalSince1970: 1_710_200_000)
        )

        let payload = DestinationRoutingAlertNotificationDeliverer.slackPayload(for: notification, channel: "identity-ops")
        XCTAssertEqual(payload.channel, "identity-ops")
        XCTAssertEqual(payload.text, "Alert triggered: auth failure spikes")
        XCTAssertEqual(payload.attachments.first?.fields.first?.value, "api")
    }
}
