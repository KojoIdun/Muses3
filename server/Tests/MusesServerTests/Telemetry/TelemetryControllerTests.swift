import XCTest
import XCTVapor
@testable import MusesServer

/// Manifest-closeout controller-level checks for telemetry routes.
final class AuditManifestTelemetryControllerTests: XCTestCase {

    func testCatalogRouteReturnsCatalogSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/catalog", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)

            let body = try response.content.decode(TelemetryCatalogResponse.self)
            XCTAssertEqual(body.catalogVersion, TelemetryCatalog.catalogVersion)
            XCTAssertEqual(body.eventNames, TelemetryCatalog.allowedEventNames.sorted())
            XCTAssertEqual(body.errorCodes, TelemetryCatalog.allowedErrorCodes.sorted())
        })
    }

    func testCatalogRouteIsDeterministicAcrossRepeatedCalls() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: TelemetryController())

        var first: TelemetryCatalogResponse?

        try app.test(.GET, "telemetry/catalog", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            first = try response.content.decode(TelemetryCatalogResponse.self)
        })

        try app.test(.GET, "telemetry/catalog", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let second = try response.content.decode(TelemetryCatalogResponse.self)
            XCTAssertEqual(second, first)
        })
    }

    func testTelemetryRouteCollectionDoesNotExposeUnexpectedPath() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/does-not-exist", afterResponse: { response in
            XCTAssertEqual(response.status, .notFound)
        })
    }
}
