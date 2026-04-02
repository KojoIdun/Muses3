import XCTest
@testable import Muses3

/// Manifest-closeout parity checks that guard catalog drift at the app layer.
final class AuditManifestTelemetryCatalogParityTests: XCTestCase {

    func testCatalogVersionIsNonEmptyAndNamespaced() {
        let version = ObservabilityCatalog.catalogVersion

        XCTAssertFalse(version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertTrue(version.hasPrefix("catalog_"), "Expected catalog hash prefix")
    }

    func testCatalogContainsCoreTelemetryEvents() {
        XCTAssertTrue(ObservabilityCatalog.contains(eventName: "navigation.route_transition"))
        XCTAssertTrue(ObservabilityCatalog.contains(eventName: "network.request.started"))
        XCTAssertTrue(ObservabilityCatalog.contains(eventName: "network.request.completed"))
    }

    func testCatalogContainsCoreErrorCodes() {
        XCTAssertTrue(ObservabilityCatalog.contains(errorCode: "AUTH_VERIFICATION_FAILED"))
        XCTAssertTrue(ObservabilityCatalog.contains(errorCode: "NETWORK_UNAVAILABLE"))
    }

    func testNoDuplicateEventEntriesExist() {
        let names = ObservabilityCatalog.eventNames
        XCTAssertEqual(names.count, Set(names).count)
    }

    func testNoDuplicateErrorEntriesExist() {
        let codes = ObservabilityCatalog.errorCodes
        XCTAssertEqual(codes.count, Set(codes).count)
    }

    func testAllNamesCanRoundTripThroughContains() {
        for name in ObservabilityCatalog.eventNames {
            XCTAssertTrue(ObservabilityCatalog.contains(eventName: name), "Expected contains(eventName:) to include \(name)")
        }
    }

    func testAllErrorCodesCanRoundTripThroughContains() {
        for code in ObservabilityCatalog.errorCodes {
            XCTAssertTrue(ObservabilityCatalog.contains(errorCode: code), "Expected contains(errorCode:) to include \(code)")
        }
    }
}
