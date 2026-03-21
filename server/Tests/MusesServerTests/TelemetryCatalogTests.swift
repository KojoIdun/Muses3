import XCTest
@testable import MusesServer

final class TelemetryCatalogTests: XCTestCase {
    func testContainsRecognizesCatalogedTelemetryArtifacts() {
        XCTAssertTrue(TelemetryCatalog.contains(eventName: "navigation.route_transition"))
        XCTAssertTrue(TelemetryCatalog.contains(errorCode: "REALTIME_CONNECTION_FAILED"))
        XCTAssertFalse(TelemetryCatalog.contains(eventName: "navigation.route.unknown"))
        XCTAssertFalse(TelemetryCatalog.contains(errorCode: "NONEXISTENT_ERROR"))
    }

    func testEventFamilyClassifiesAnalyticsDiagnosticAndPerformanceEvents() {
        XCTAssertEqual(TelemetryCatalog.eventFamily(for: "auth.login.started"), "analytics")
        XCTAssertEqual(TelemetryCatalog.eventFamily(for: "offline_queue.replay.failed"), "diagnostic")
        XCTAssertEqual(TelemetryCatalog.eventFamily(for: "network.request.completed"), "performance")
        XCTAssertEqual(TelemetryCatalog.eventFamily(for: "media.upload.duration"), "performance")
    }

    func testFeatureAreaMapsNewObservabilityNamespaces() {
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "session.refresh.failed"), "authentication")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "navigation.deep_link.resolution"), "platform_core")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "realtime.reconnect.scheduled"), "messaging")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "messaging.presenter.screen_entered"), "messaging")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "commerce.presenter.screen_entered"), "commerce")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "explore.presenter.screen_entered"), "explore_search")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "background.job.duration"), "background_jobs")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "notification.opened"), "notifications")
    }

    func testErrorMetadataDefaultsMatchCatalogExpectations() {
        XCTAssertEqual(TelemetryCatalog.errorCategory(for: "AUTH_SESSION_EXPIRED"), "authentication")
        XCTAssertEqual(TelemetryCatalog.errorCategory(for: "NETWORK_UNAVAILABLE"), "network")
        XCTAssertEqual(TelemetryCatalog.defaultSeverity(for: "BACKGROUND_JOB_TIMED_OUT"), "critical")
        XCTAssertEqual(TelemetryCatalog.defaultSeverity(for: "VALIDATION_FAILED"), "warning")
        XCTAssertEqual(TelemetryCatalog.defaultRetryable(for: "OFFLINE_QUEUE_REPLAY_FAILED"), "true")
        XCTAssertEqual(TelemetryCatalog.defaultRetryable(for: "MESSAGE_SEND_FAILED"), "false")
        XCTAssertEqual(TelemetryCatalog.defaultUserVisible(for: "UNKNOWN"), "false")
        XCTAssertEqual(TelemetryCatalog.defaultUserVisible(for: "AUTH_VERIFICATION_FAILED"), "true")
    }

    func testCatalogVersionStatusClassifiesMatchedMismatchedAndMissingVersions() {
        XCTAssertEqual(
            TelemetryCatalogVersionStatus.classify(
                clientCatalogVersion: TelemetryCatalog.catalogVersion,
                serverCatalogVersion: TelemetryCatalog.catalogVersion
            ),
            .matched
        )
        XCTAssertEqual(
            TelemetryCatalogVersionStatus.classify(
                clientCatalogVersion: "catalog_client_v1",
                serverCatalogVersion: TelemetryCatalog.catalogVersion
            ),
            .mismatched
        )
        XCTAssertEqual(
            TelemetryCatalogVersionStatus.classify(
                clientCatalogVersion: nil,
                serverCatalogVersion: TelemetryCatalog.catalogVersion
            ),
            .missing
        )
        XCTAssertEqual(
            TelemetryCatalogVersionStatus.classify(
                clientCatalogVersion: "",
                serverCatalogVersion: TelemetryCatalog.catalogVersion
            ),
            .missing
        )
    }

    func testObservabilityEventsResolveToDiagnosticPlatformCoreFamilies() {
        XCTAssertEqual(TelemetryCatalog.eventFamily(for: "observability.catalog.verified"), "diagnostic")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "observability.catalog.verified"), "platform_core")
        XCTAssertEqual(TelemetryCatalog.eventFamily(for: "app.lifecycle.backgrounded"), "diagnostic")
        XCTAssertEqual(TelemetryCatalog.featureArea(for: "app.lifecycle.backgrounded"), "platform_core")
    }
}
