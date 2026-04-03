import XCTVapor
@testable import MusesServer

final class HealthControllerTests: XCTestCase {
    func testHealthEndpointReturnsOKStatusPayload() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: HealthController())

        try await app.testing().test(.GET, "health") { response async in
            XCTAssertEqual(response.status, .ok)
            let body = response.body.string
            XCTAssertTrue(body.contains("\"status\":\"ok\""))
        }
    }
}

private extension ByteBuffer {
    var string: String {
        String(buffer: self)
    }
}
