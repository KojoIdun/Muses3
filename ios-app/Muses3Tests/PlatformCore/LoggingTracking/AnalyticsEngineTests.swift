import XCTest
@testable import Muses3

/// Manifest-closeout tests for telemetry delivery configuration behavior.
///
/// These tests intentionally target the concrete API surface that exists today,
/// so they can guard Phase 2 closure semantics without introducing fragile
/// assumptions about internal engine wiring.
final class AuditManifestAnalyticsEngineTests: XCTestCase {

    func testDeliveryConfigurationUsesExpectedSafeDefaults() {
        let config = TelemetryDeliveryConfiguration.default

        XCTAssertEqual(config.flushInterval, 30)
        XCTAssertEqual(config.maxBatchesPerFlush, 5)
        XCTAssertEqual(config.batchSize, 50)
        XCTAssertEqual(config.maxBackoffSeconds, 300)
    }

    func testDeliveryConfigurationClampsInvalidFlushInterval() {
        let config = TelemetryDeliveryConfiguration(
            flushInterval: 0,
            maxBatchesPerFlush: 5,
            batchSize: 50,
            maxBackoffSeconds: 300
        )

        XCTAssertEqual(config.flushInterval, 1)
        XCTAssertEqual(config.maxBatchesPerFlush, 5)
        XCTAssertEqual(config.batchSize, 50)
        XCTAssertEqual(config.maxBackoffSeconds, 300)
    }

    func testDeliveryConfigurationClampsInvalidBatchAndBatchCount() {
        let config = TelemetryDeliveryConfiguration(
            flushInterval: 30,
            maxBatchesPerFlush: 0,
            batchSize: -10,
            maxBackoffSeconds: 300
        )

        XCTAssertEqual(config.maxBatchesPerFlush, 1)
        XCTAssertEqual(config.batchSize, 1)
        XCTAssertEqual(config.flushInterval, 30)
        XCTAssertEqual(config.maxBackoffSeconds, 300)
    }

    func testDeliveryConfigurationClampsInvalidBackoff() {
        let config = TelemetryDeliveryConfiguration(
            flushInterval: 30,
            maxBatchesPerFlush: 5,
            batchSize: 50,
            maxBackoffSeconds: 0
        )

        XCTAssertEqual(config.maxBackoffSeconds, 1)
        XCTAssertEqual(config.flushInterval, 30)
        XCTAssertEqual(config.maxBatchesPerFlush, 5)
        XCTAssertEqual(config.batchSize, 50)
    }

    func testDeliveryConfigurationPreservesExplicitValidOverrides() {
        let config = TelemetryDeliveryConfiguration(
            flushInterval: 20,
            maxBatchesPerFlush: 7,
            batchSize: 75,
            maxBackoffSeconds: 120
        )

        XCTAssertEqual(config.flushInterval, 20)
        XCTAssertEqual(config.maxBatchesPerFlush, 7)
        XCTAssertEqual(config.batchSize, 75)
        XCTAssertEqual(config.maxBackoffSeconds, 120)
    }

    func testDeliveryConfigurationRemainsEquatableForDiagnosticsAssertions() {
        let a = TelemetryDeliveryConfiguration(
            flushInterval: 15,
            maxBatchesPerFlush: 4,
            batchSize: 40,
            maxBackoffSeconds: 60
        )

        let b = TelemetryDeliveryConfiguration(
            flushInterval: 15,
            maxBatchesPerFlush: 4,
            batchSize: 40,
            maxBackoffSeconds: 60
        )

        XCTAssertEqual(a, b)
    }
}
