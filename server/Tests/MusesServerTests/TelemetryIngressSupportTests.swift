import Foundation
import XCTest
@testable import MusesServer

final class TelemetryIngressSupportTests: XCTestCase {
    func testMakeAnalyticsEventBuildsTelemetryContextAndKind() {
        let actorID = UUID()
        let incoming = IncomingTelemetryEvent(
            id: UUID(),
            name: "navigation.route_transition",
            occurredAt: Date(timeIntervalSince1970: 1_710_000_100),
            payload: [
                "route": "/feed",
                "worker_name": "fanout",
                "runtime": "ios"
            ],
            requestID: "req-1",
            traceID: "trace-1",
            actorID: actorID,
            sourceRuntime: nil
        )

        let event = TelemetryIngressSupport.makeAnalyticsEvent(from: incoming, kind: "event")

        XCTAssertEqual(event.name, incoming.name)
        XCTAssertEqual(event.context.requestID, "req-1")
        XCTAssertEqual(event.context.traceID, "trace-1")
        XCTAssertEqual(event.context.actorID, actorID)
        XCTAssertEqual(event.context.route, "/feed")
        XCTAssertEqual(event.context.workerName, "fanout")
        XCTAssertEqual(event.context.source, "ios")
        XCTAssertEqual(event.payload["kind"], "event")
    }

    func testInferredRuntimePrefersExplicitRuntimeAndKnownSources() {
        XCTAssertEqual(TelemetryIngressSupport.inferredRuntime(for: makeIncomingEvent(name: "error.report.captured", payload: ["runtime": "dependency"])), "dependency")
        XCTAssertEqual(TelemetryIngressSupport.inferredRuntime(for: makeIncomingEvent(name: "error.report.captured", payload: ["runtime": "mobile_app"])), "ios")
        XCTAssertEqual(TelemetryIngressSupport.inferredRuntime(for: makeIncomingEvent(name: "error.report.captured", payload: ["source": "background_worker"])), "worker")
        XCTAssertEqual(TelemetryIngressSupport.inferredRuntime(for: makeIncomingEvent(name: "error.report.captured", payload: ["source": "mobile_app"])), "ios")
        XCTAssertEqual(TelemetryIngressSupport.inferredRuntime(for: makeIncomingEvent(name: "ios.crash.reported", payload: [:])), "ios")
        XCTAssertEqual(TelemetryIngressSupport.inferredRuntime(for: makeIncomingEvent(name: "error.report.captured", payload: [:])), "api")
    }


    func testTypedSourceRuntimeTakesPrecedenceOverPayloadRuntimeHints() {
        let event = IncomingTelemetryEvent(
            id: UUID(),
            name: "error.report.captured",
            occurredAt: Date(timeIntervalSince1970: 1_710_000_200),
            payload: ["runtime": "dependency", "source": "worker"],
            requestID: nil,
            traceID: nil,
            actorID: nil,
            sourceRuntime: .ios
        )

        XCTAssertEqual(TelemetryIngressSupport.inferredRuntime(for: event), "ios")
        XCTAssertEqual(
            TelemetryIngressSupport.runtimeValue(for: event.payload, explicitSourceRuntime: event.sourceRuntime, fallback: "event"),
            "ios"
        )
    }

    func testRuntimeValueNormalizesLegacyAliasesWhenTypedRuntimeMissing() {
        XCTAssertEqual(
            TelemetryIngressSupport.runtimeValue(for: ["runtime": "mobile_app"], explicitSourceRuntime: nil, fallback: "event"),
            "ios"
        )
        XCTAssertEqual(
            TelemetryIngressSupport.runtimeValue(for: ["runtime": "mobile-app"], explicitSourceRuntime: nil, fallback: "event"),
            "ios"
        )
        XCTAssertEqual(
            TelemetryIngressSupport.runtimeValue(for: ["source": "backend"], explicitSourceRuntime: nil, fallback: "event"),
            "api"
        )
    }

    func testIncomingEventDecodingMapsLegacyPayloadRuntimeToTypedSourceRuntime() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let json = """
        {
          "id": "89D604A8-233D-4B92-A1B8-0209FB5182A4",
          "name": "error.report.captured",
          "occurredAt": "2026-03-31T21:15:00Z",
          "payload": {
            "runtime": "ios",
            "source": "legacy_mobile"
          }
        }
        """.data(using: .utf8)!

        let event = try decoder.decode(IncomingTelemetryEvent.self, from: json)

        XCTAssertEqual(event.sourceRuntime, .ios)
    }

    func testIncomingEventDecodingMapsLegacyPayloadSourceToTypedSourceRuntimeWhenRuntimeMissing() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let json = """
        {
          "id": "9DDF9A7E-B677-4A4F-B388-E066FBF36A3F",
          "name": "error.report.captured",
          "occurredAt": "2026-03-31T21:30:00Z",
          "payload": {
            "source": "worker"
          }
        }
        """.data(using: .utf8)!

        let event = try decoder.decode(IncomingTelemetryEvent.self, from: json)

        XCTAssertEqual(event.sourceRuntime, .worker)
    }

    func testIncomingEventDecodingMapsLegacyRuntimeAliasToTypedSourceRuntime() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let json = """
        {
          "id": "E2BEAB08-3A91-43B4-84D5-95A71FCC2EA1",
          "name": "error.report.captured",
          "occurredAt": "2026-03-31T21:45:00Z",
          "payload": {
            "runtime": "mobile_app"
          }
        }
        """.data(using: .utf8)!

        let event = try decoder.decode(IncomingTelemetryEvent.self, from: json)

        XCTAssertEqual(event.sourceRuntime, .ios)
    }

    func testFingerprintRoutesToRuntimeSpecificStrategies() {
        let worker = makeIncomingEvent(name: "error.report.captured", payload: [
            "worker_name": "analytics_flush",
            "error_code": "BACKGROUND_JOB_TIMED_OUT",
            "operation": "flush",
            "message": "Job 42 timed out"
        ])
        XCTAssertEqual(
            TelemetryIngressSupport.fingerprint(for: worker, runtime: "worker"),
            TriageFingerprinting.workerFailureFingerprint(name: "analytics_flush", errorCode: "BACKGROUND_JOB_TIMED_OUT", operation: "flush", message: "Job 42 timed out")
        )

        let dependency = makeIncomingEvent(name: "error.report.captured", payload: [
            "dependency": "stripe",
            "operation": "charge",
            "error_code": "PAYMENT_DECLINED",
            "status": "502",
            "message": "Gateway 502"
        ])
        XCTAssertEqual(
            TelemetryIngressSupport.fingerprint(for: dependency, runtime: "dependency"),
            TriageFingerprinting.dependencyFailureFingerprint(dependency: "stripe", operation: "charge", errorCode: "PAYMENT_DECLINED", status: "502", message: "Gateway 502")
        )

        let crash = makeIncomingEvent(name: "error.report.captured", payload: [
            "exception_type": "SIGABRT",
            "signal_name": "SIGABRT",
            "app_version": "1.0",
            "top_frame": "ViewController crashed + 32"
        ])
        XCTAssertEqual(
            TelemetryIngressSupport.fingerprint(for: crash, runtime: "ios"),
            TriageFingerprinting.crashReportFingerprint(exceptionType: "SIGABRT", signalName: "SIGABRT", appVersion: "1.0", topFrame: "ViewController crashed + 32")
        )

        let api = makeIncomingEvent(name: "error.report.captured", payload: [
            "error_category": "validation",
            "error_code": "VALIDATION_FAILED",
            "route": "/signup",
            "message": "Field 123 is invalid"
        ])
        XCTAssertEqual(
            TelemetryIngressSupport.fingerprint(for: api, runtime: "api"),
            TriageFingerprinting.fingerprint(runtime: "api", family: "api_error", components: ["validation", "VALIDATION_FAILED", "/signup", TriageFingerprinting.normalizeMessage("Field 123 is invalid")])
        )
    }

    func testEnrichedErrorPayloadAddsFingerprintRuntimeAndOwnership() {
        let event = makeIncomingEvent(name: "error.report.captured", payload: [
            "source": "ios_app",
            "error_code": "AUTH_VERIFICATION_FAILED",
            "feature_area": "authentication",
            "message": "Verification failed for user 123"
        ])

        let payload = TelemetryIngressSupport.enrichedErrorPayload(for: event)

        XCTAssertEqual(payload["runtime"], "ios")
        XCTAssertEqual(payload["owning_team"], "identity")
        XCTAssertEqual(payload["runbook_owner"], "identity-oncall")
        XCTAssertEqual(payload["runbook_url"], "/runbooks/identity/auth-failures")
        XCTAssertEqual(
            payload["error_fingerprint"],
            TriageFingerprinting.crashReportFingerprint(exceptionType: nil, signalName: nil, appVersion: nil, topFrame: nil)
        )
    }

    func testClientSourceChecksNormalizeCaseWhitespaceAndHyphenAliases() {
        let crash = makeIncomingEvent(name: "ios.crash.reported", payload: [
            "runtime": "ios",
            "source": " Crash-Reporter "
        ])
        XCTAssertTrue(TelemetryIngressSupport.isClientCrashReport(crash))

        let diagnostics = makeIncomingEvent(name: "diagnostics.snapshot", payload: [
            "runtime": "ios",
            "source": "Observability-Center"
        ])
        XCTAssertTrue(TelemetryIngressSupport.isClientDiagnosticSnapshot(diagnostics))
    }

    func testFingerprintRoutingSupportsRuntimeAliasNormalization() {
        let worker = makeIncomingEvent(name: "error.report.captured", payload: [
            "worker_name": "retry_worker",
            "operation": "retry"
        ])

        XCTAssertEqual(
            TelemetryIngressSupport.fingerprint(for: worker, runtime: "background-worker"),
            TriageFingerprinting.workerFailureFingerprint(name: "retry_worker", errorCode: nil, operation: "retry", message: nil)
        )
    }


    func testRuntimeResolutionDebugMetadataIncludesCanonicalResolutionSource() {
        let event = makeIncomingEvent(name: "error.report.captured", payload: [
            "runtime": "mobile_app"
        ])

        let metadata = TelemetryIngressRuntimeClassifier.runtimeResolutionDebugMetadata(
            for: event,
            fallback: "event",
            allowRawSourceFallback: true
        )

        XCTAssertEqual(metadata["resolved_runtime_value"], "ios")
        XCTAssertEqual(metadata["resolved_runtime_typed"], "ios")
        XCTAssertEqual(metadata["runtime_resolution_source"], "inferredRuntime")
        XCTAssertEqual(metadata["runtime_from_inferred"], "true")
    }

    func testResolveFromPayloadUsesCanonicalRequestShapeAcrossCallSites() {
        let resolution = TelemetryIngressRuntimeClassifier.resolveFromPayload(
            payload: ["source": "background_worker"],
            explicitSourceRuntime: nil,
            fallback: "event",
            eventName: "queue.flush.failed",
            allowRawSourceFallback: true
        )

        XCTAssertEqual(resolution.value, "worker")
        XCTAssertEqual(resolution.typedRuntime, .worker)
        XCTAssertEqual(resolution.source, .inferredRuntime)
        XCTAssertFalse(resolution.usedFallback)
    }

    func testResolutionSourceAndTypedRuntimeHelpersStayAligned() {
        let event = makeIncomingEvent(name: "ios.crash.reported", payload: [:])

        XCTAssertEqual(
            TelemetryIngressRuntimeClassifier.resolutionSource(
                for: event,
                fallback: "event",
                allowRawSourceFallback: false
            ),
            .inferredRuntime
        )
        XCTAssertEqual(
            TelemetryIngressRuntimeClassifier.resolvedTypedRuntime(
                payload: ["source": "backend_api"],
                explicitSourceRuntime: nil,
                fallback: "event"
            ),
            .api
        )
    }

    private func makeIncomingEvent(name: String, payload: [String: String]) -> IncomingTelemetryEvent {
        IncomingTelemetryEvent(
            id: UUID(),
            name: name,
            occurredAt: Date(timeIntervalSince1970: 1_710_000_000),
            payload: payload,
            requestID: "req-test",
            traceID: "trace-test",
            actorID: UUID(),
            sourceRuntime: nil
        )
    }
}
