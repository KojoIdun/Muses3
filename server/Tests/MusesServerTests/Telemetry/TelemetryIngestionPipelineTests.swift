import Foundation
import XCTest
@testable import MusesServer

/// Manifest-closeout ingestion-pipeline checks.
///
/// This suite complements existing tests by asserting key validation and
/// enrichment behaviors that the audit closure gates rely on.
final class AuditManifestTelemetryIngestionPipelineCoverageTests: XCTestCase {
    private let pipeline = TelemetryIngestionPipeline()

    func testValidateEventAcceptsKnownCatalogName() {
        let event = makeEvent(name: "navigation.route_transition")
        XCTAssertNil(pipeline.validateEvent(event))
    }

    func testValidateEventRejectsUnknownCatalogName() {
        let event = makeEvent(name: "event.unknown.for.audit")

        let failure = pipeline.validateEvent(event)

        XCTAssertNotNil(failure)
        XCTAssertEqual(failure?.status, .unprocessableEntity)
        XCTAssertEqual(failure?.validationResult, TelemetryValidationResultCode.rejectedUncatalogedEventName)
        XCTAssertEqual(failure?.reason, "Uncataloged telemetry event: event.unknown.for.audit")
    }

    func testValidateErrorAllowsMissingErrorCodeForCompatibility() {
        let event = makeEvent(name: "error.report.captured", payload: [:])

        let failure = pipeline.validateError(event)

        XCTAssertNil(failure)
    }

    func testValidateErrorRejectsUnknownErrorCode() {
        let event = makeEvent(
            name: "error.report.captured",
            payload: ["error_code": "UNKNOWN_FOR_TEST_ONLY"]
        )

        let failure = pipeline.validateError(event)

        XCTAssertNotNil(failure)
        XCTAssertEqual(failure?.status, .unprocessableEntity)
        XCTAssertEqual(failure?.validationResult, TelemetryValidationResultCode.rejectedUncatalogedErrorCode)
        XCTAssertEqual(failure?.errorCode, "UNKNOWN_FOR_TEST_ONLY")
    }

    func testEnrichEventResolvesRuntimeFieldFromTypedSource() {
        let event = makeEvent(
            name: "navigation.route_transition",
            payload: [:],
            sourceRuntime: .ios
        )

        let enriched = pipeline.enrichEvent(event)

        XCTAssertEqual(enriched.sourceRuntime, .ios)
        XCTAssertEqual(enriched.payload["runtime"], "ios")
    }

    func testValidatePerformanceMetricNameAcceptsKnownMetric() {
        let failure = pipeline.validatePerformanceMetricName("feed.render.latency")
        XCTAssertNil(failure)
    }

    func testValidatePerformanceMetricNameRejectsUnknownMetric() {
        let failure = pipeline.validatePerformanceMetricName("metric.unknown.audit")

        XCTAssertNotNil(failure)
        XCTAssertEqual(failure?.validationResult, TelemetryValidationResultCode.rejectedUncatalogedMetricName)
        XCTAssertEqual(failure?.reason, "Uncataloged telemetry metric: metric.unknown.audit")
    }

    private func makeEvent(
        name: String,
        payload: [String: String] = [:],
        sourceRuntime: TelemetrySourceRuntime? = nil
    ) -> IncomingTelemetryEvent {
        IncomingTelemetryEvent(
            id: UUID(),
            name: name,
            occurredAt: Date(timeIntervalSince1970: 1_710_000_000),
            payload: payload,
            requestID: "req-manifest",
            traceID: "trace-manifest",
            actorID: nil,
            sourceRuntime: sourceRuntime
        )
    }
}
