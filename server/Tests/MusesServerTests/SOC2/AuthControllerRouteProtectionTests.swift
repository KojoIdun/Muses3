import XCTVapor
@testable import MusesServer

final class AuthControllerRouteProtectionTests: XCTestCase {
    func testSessionsEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.GET, "/auth/sessions") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

    func testSessionRevokeEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.POST, "/auth/sessions/revoke", beforeRequest: { req in
            try req.content.encode(["sessionID": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"]) 
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }
    func testSessionRevokeAllEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.POST, "/auth/sessions/revoke-all") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

}
