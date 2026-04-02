import Foundation
import XCTest
@testable import MusesServer

final class TelemetryIngestionPipelineTests: XCTestCase {
    private let pipeline = TelemetryIngestionPipeline()

    func testValidateEventRejectsUncatalogedEventName() {
        let event = makeEvent(name: "event.not_in_catalog")

        let failure = pipeline.validateEvent(event)

        XCTAssertNotNil(failure)
        XCTAssertEqual(failure?.status, .unprocessableEntity)
        XCTAssertEqual(failure?.validationResult, TelemetryValidationResultCode.rejectedUncatalogedEventName)
    }

    func testValidateEventAcceptsCatalogedEventName() {
        let event = makeEvent(name: "navigation.route_transition")

        XCTAssertNil(pipeline.validateEvent(event))
    }

    func testValidateErrorRejectsUncatalogedErrorCode() {
        let event = makeEvent(
            name: "error.report.captured",
            payload: ["error_code": "NOT_IN_CATALOG"]
        )

        let failure = pipeline.validateError(event)

        XCTAssertNotNil(failure)
        XCTAssertEqual(failure?.validationResult, TelemetryValidationResultCode.rejectedUncatalogedErrorCode)
        XCTAssertEqual(failure?.errorCode, "NOT_IN_CATALOG")
    }

    func testValidateErrorRejectsUncatalogedErrorEventNameBeforeErrorCode() {
        let event = makeEvent(
            name: "error.not_in_catalog",
            payload: ["error_code": "AUTH_VERIFICATION_FAILED"]
        )

        let failure = pipeline.validateError(event)

        XCTAssertNotNil(failure)
        XCTAssertEqual(failure?.validationResult, TelemetryValidationResultCode.rejectedUncatalogedEventName)
        XCTAssertEqual(failure?.reason, "Uncataloged telemetry event: error.not_in_catalog")
    }

    func testEnrichErrorPreservesTypedSourceRuntime() {
        let event = makeEvent(
            name: "error.report.captured",
            payload: ["error_code": "AUTH_VERIFICATION_FAILED"],
            sourceRuntime: .ios
        )

        let enriched = pipeline.enrichError(event)

        XCTAssertEqual(enriched.sourceRuntime, .ios)
        XCTAssertEqual(enriched.payload["runtime"], "ios")
        XCTAssertNotNil(enriched.payload["error_fingerprint"])
    }

    func testValidatePerformanceMetricNameUsesCatalogValidation() {
        let failure = pipeline.validatePerformanceMetricName("metric.not_in_catalog")
        XCTAssertNotNil(failure)
        XCTAssertEqual(failure?.validationResult, TelemetryValidationResultCode.rejectedUncatalogedMetricName)
        XCTAssertEqual(failure?.reason, "Uncataloged telemetry metric: metric.not_in_catalog")
        XCTAssertNil(pipeline.validatePerformanceMetricName("feed.render.latency"))
    }

    func testValidatePerformanceMetricUsesMetricObjectName() {
        let rejected = PerformanceMetric(name: "metric.not_in_catalog", durationMs: 120, payload: [:])
        let accepted = PerformanceMetric(name: "feed.render.latency", durationMs: 120, payload: [:])

        XCTAssertNotNil(pipeline.validatePerformanceMetric(rejected))
        XCTAssertNil(pipeline.validatePerformanceMetric(accepted))
    }


    func testMakeErrorIngestionRequestUsesEnrichedPayloadAndErrorAttemptShape() {
        let event = makeEvent(
            name: "error.report.captured",
            payload: [
                "error_code": "AUTH_VERIFICATION_FAILED",
                "source": "ios_app",
                "feature_area": "authentication"
            ]
        )

        let request = TelemetryIngestionRequestFactory.makeErrorIngestionRequest(
            event: event,
            pipeline: pipeline
        )

        XCTAssertEqual(request.event.name, event.name)
        XCTAssertEqual(request.analyticsEvent.name, event.name)
        XCTAssertEqual(request.attemptContext.eventID, event.id)
        XCTAssertEqual(request.attemptContext.errorCode, "AUTH_VERIFICATION_FAILED")
        XCTAssertEqual(request.analyticsEvent.payload["kind"], "error")
        XCTAssertEqual(request.analyticsEvent.payload["runtime"], "ios")
        XCTAssertNotNil(request.event.payload["error_fingerprint"])
    }

    func testMakeMetricIngestionRequestUsesCanonicalPayloadForAcceptedAndRejectedAttempts() {
        let metric = PerformanceMetric(
            name: "feed.render.latency",
            durationMs: 320,
            payload: [
                "catalog_version": "catalog_client_v4",
                "runtime": "mobile_app"
            ]
        )

        let request = TelemetryIngestionRequestFactory.makeMetricIngestionRequest(metric: metric)
        let acceptedContext = request.acceptedAttemptContext(eventID: UUID())

        XCTAssertEqual(request.payload["duration_ms"], "320")
        XCTAssertEqual(request.rejectedAttemptContext.clientCatalogVersion, "catalog_client_v4")
        XCTAssertEqual(request.rejectedAttemptContext.sourceRuntime, "ios")
        XCTAssertEqual(acceptedContext.clientCatalogVersion, "catalog_client_v4")
        XCTAssertEqual(acceptedContext.sourceRuntime, "ios")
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
            requestID: "req-test",
            traceID: "trace-test",
            actorID: nil,
            sourceRuntime: sourceRuntime
        )
    }
}
