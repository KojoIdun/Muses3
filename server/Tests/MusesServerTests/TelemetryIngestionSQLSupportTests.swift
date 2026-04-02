import Foundation
import XCTest
@testable import MusesServer

final class TelemetryIngestionSQLSupportTests: XCTestCase {
    func testRequestSpanEnvelopeBuildsFromSnakeCaseKeys() {
        let occurredAt = Date(timeIntervalSince1970: 1_710_000_000)
        let payload: [String: String] = [
            "trace_id": "trace-123",
            "span_id": "span-abc",
            "parent_span_id": "parent-xyz",
            "span_type": "db",
            "span_name": "Query.execute",
            "started_at": "2026-03-20T12:00:00Z",
            "ended_at": "2026-03-20T12:00:01Z",
            "status": "ok",
            "route": "/feed"
        ]

        let envelope = TelemetryIngestionSQLSupport.requestSpanEnvelope(
            from: payload,
            occurredAt: occurredAt
        )

        XCTAssertNotNil(envelope)
        XCTAssertEqual(envelope?.traceID, "trace-123")
        XCTAssertEqual(envelope?.spanID, "span-abc")
        XCTAssertEqual(envelope?.parentSpanID, "parent-xyz")
        XCTAssertEqual(envelope?.spanType, "db")
        XCTAssertEqual(envelope?.name, "Query.execute")
        XCTAssertEqual(envelope?.status, "ok")
        XCTAssertEqual(envelope?.durationMs, 1000)
    }

    func testRequestSpanEnvelopeSupportsLegacyCamelCaseAndFallbackName() {
        let occurredAt = Date(timeIntervalSince1970: 1_710_000_000)
        let payload: [String: String] = [
            "traceID": "trace-camel",
            "spanID": "span-camel",
            "operation": "hydrateTimeline",
            "duration_ms": "245",
            "status": "warning"
        ]

        let envelope = TelemetryIngestionSQLSupport.requestSpanEnvelope(
            from: payload,
            occurredAt: occurredAt,
            defaultName: "telemetry-op"
        )

        XCTAssertNotNil(envelope)
        XCTAssertEqual(envelope?.traceID, "trace-camel")
        XCTAssertEqual(envelope?.spanID, "span-camel")
        XCTAssertEqual(envelope?.name, "hydrateTimeline")
        XCTAssertEqual(envelope?.durationMs, 245)
        XCTAssertEqual(envelope?.status, "warning")
    }

    func testRequestSpanEnvelopeReturnsNilWhenTraceOrSpanMissing() {
        let occurredAt = Date(timeIntervalSince1970: 1_710_000_000)
        XCTAssertNil(TelemetryIngestionSQLSupport.requestSpanEnvelope(from: [:], occurredAt: occurredAt))
        XCTAssertNil(
            TelemetryIngestionSQLSupport.requestSpanEnvelope(
                from: ["trace_id": "only-trace"],
                occurredAt: occurredAt
            )
        )
        XCTAssertNil(
            TelemetryIngestionSQLSupport.requestSpanEnvelope(
                from: ["span_id": "only-span"],
                occurredAt: occurredAt
            )
        )
    }

    func testParseDateParsesFractionalAndNonFractionalISO8601() {
        let withFractional = TelemetryIngestionSQLSupport.parseDate("2026-03-20T12:00:00.123Z")
        let withoutFractional = TelemetryIngestionSQLSupport.parseDate("2026-03-20T12:00:00Z")
        let invalid = TelemetryIngestionSQLSupport.parseDate("not-a-date")

        XCTAssertNotNil(withFractional)
        XCTAssertNotNil(withoutFractional)
        XCTAssertNil(invalid)
    }

    func testStableUUIDIsDeterministicByNamespaceAndValue() {
        let first = TelemetryIngestionSQLSupport.stableUUID(namespace: "request-span", value: "trace:span")
        let second = TelemetryIngestionSQLSupport.stableUUID(namespace: "request-span", value: "trace:span")
        let third = TelemetryIngestionSQLSupport.stableUUID(namespace: "request-span", value: "trace:span-2")

        XCTAssertEqual(first, second)
        XCTAssertNotEqual(first, third)
    }

    func testCompactPayloadJSONSortsKeysAndReturnsNilForEmptyPayload() {
        let payload: [String: String] = [
            "z": "last",
            "a": "first"
        ]
        let compact = TelemetryIngestionSQLSupport.compactPayloadJSON(payload)

        XCTAssertEqual(compact, "{\"a\":\"first\",\"z\":\"last\"}")
        XCTAssertNil(TelemetryIngestionSQLSupport.compactPayloadJSON([:]))
    }

    func testSQLLiteralHelpersEscapeAndFormatValues() {
        XCTAssertEqual(TelemetryIngestionSQLSupport.sqlLiteral("O'Brien"), "'O''Brien'")
        XCTAssertEqual(TelemetryIngestionSQLSupport.nullableLiteral(nil), "NULL")
        XCTAssertEqual(TelemetryIngestionSQLSupport.nullableLiteral("ok"), "'ok'")
        XCTAssertEqual(TelemetryIngestionSQLSupport.nullableUUIDLiteral("invalid"), "NULL")
        XCTAssertEqual(
            TelemetryIngestionSQLSupport.nullableUUIDLiteral("11111111-1111-1111-1111-111111111111"),
            "'11111111-1111-1111-1111-111111111111'::uuid"
        )
        XCTAssertEqual(TelemetryIngestionSQLSupport.nullableDoubleLiteral("3.14"), "3.14")
        XCTAssertEqual(TelemetryIngestionSQLSupport.nullableDoubleLiteral("oops"), "NULL")
        XCTAssertEqual(TelemetryIngestionSQLSupport.nullableIntLiteral("42"), "42")
        XCTAssertEqual(TelemetryIngestionSQLSupport.nullableIntLiteral("oops"), "NULL")
        XCTAssertEqual(TelemetryIngestionSQLSupport.intLiteral("7"), "7")
        XCTAssertEqual(TelemetryIngestionSQLSupport.intLiteral("oops"), "0")
        XCTAssertEqual(TelemetryIngestionSQLSupport.boolLiteral(true), "TRUE")
        XCTAssertEqual(TelemetryIngestionSQLSupport.boolLiteral(false), "FALSE")
    }

    func testFeatureAreaInferenceMappingsRemainStable() {
        XCTAssertEqual(TelemetryIngestionSQLSupport.inferredFeatureArea(for: "auth.login.started"), "authentication")
        XCTAssertEqual(TelemetryIngestionSQLSupport.inferredFeatureArea(for: "feed.render.latency"), "feed")
        XCTAssertEqual(TelemetryIngestionSQLSupport.inferredFeatureArea(for: "messaging.send"), "messaging")
        XCTAssertEqual(TelemetryIngestionSQLSupport.inferredFeatureArea(for: "other.thing"), "platform_core")

        XCTAssertEqual(TelemetryIngestionSQLSupport.inferredEventFactFeatureArea(for: "auth.signup.started"), "authentication")
        XCTAssertEqual(TelemetryIngestionSQLSupport.inferredEventFactFeatureArea(for: "profile.viewed"), "profile")
        XCTAssertEqual(TelemetryIngestionSQLSupport.inferredEventFactFeatureArea(for: "unknown.feature"), "platform")
    }
}
