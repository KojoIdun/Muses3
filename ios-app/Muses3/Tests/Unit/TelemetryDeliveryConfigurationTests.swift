import XCTest
@testable import Muses3

final class TelemetryDeliveryConfigurationTests: XCTestCase {
    func testInitializerClampsInvalidValuesToSafeMinimums() {
        let configuration = TelemetryDeliveryConfiguration(
            flushInterval: 0,
            maxBatchesPerFlush: 0,
            batchSize: -10,
            maxBackoffSeconds: -1
        )

        XCTAssertEqual(configuration.flushInterval, 1)
        XCTAssertEqual(configuration.maxBatchesPerFlush, 1)
        XCTAssertEqual(configuration.batchSize, 1)
        XCTAssertEqual(configuration.maxBackoffSeconds, 1)
    }

    func testInitializerPreservesExplicitValidValues() {
        let configuration = TelemetryDeliveryConfiguration(
            flushInterval: 15,
            maxBatchesPerFlush: 7,
            batchSize: 125,
            maxBackoffSeconds: 60
        )

        XCTAssertEqual(configuration.flushInterval, 15)
        XCTAssertEqual(configuration.maxBatchesPerFlush, 7)
        XCTAssertEqual(configuration.batchSize, 125)
        XCTAssertEqual(configuration.maxBackoffSeconds, 60)
    }
}
