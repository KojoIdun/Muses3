import XCTVapor
@testable import MusesServer

final class HealthControllerTests: XCTestCase {
    func testHealthEndpointReturnsOK() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.get("health") { _ in HTTPStatus.ok }

        try await app.testing().test(.GET, "health") { response async in
            XCTAssertEqual(response.status, .ok)
        }
    }
}
