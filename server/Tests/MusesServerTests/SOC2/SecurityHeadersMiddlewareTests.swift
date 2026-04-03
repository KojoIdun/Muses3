import XCTVapor
@testable import MusesServer

final class SecurityHeadersMiddlewareTests: XCTestCase {
    func testSecurityHeadersAreAddedToResponses() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(SecurityHeadersMiddleware())
        app.get("ping") { _ in "pong" }

        try await app.testing().test(.GET, "ping") { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "Strict-Transport-Security"), "max-age=31536000; includeSubDomains")
            XCTAssertEqual(response.headers.first(name: "X-Frame-Options"), "DENY")
            XCTAssertEqual(response.headers.first(name: "X-Content-Type-Options"), "nosniff")
            XCTAssertEqual(response.headers.first(name: "Referrer-Policy"), "strict-origin-when-cross-origin")

            let csp = response.headers.first(name: "Content-Security-Policy")
            XCTAssertNotNil(csp)
            XCTAssertTrue(csp?.contains("default-src 'self'") == true)
        }
    }
}
