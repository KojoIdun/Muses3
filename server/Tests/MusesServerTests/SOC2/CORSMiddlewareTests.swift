import XCTVapor
@testable import MusesServer

final class CORSMiddlewareTests: XCTestCase {
    func testCORSHeadersAddedOnGetResponse() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(CORSMiddleware())
        app.get("cors") { _ in "ok" }

        try await app.testing().test(.GET, "cors", beforeRequest: { req in
            req.headers.replaceOrAdd(name: "Origin", value: "https://example.com")
        }) { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "Access-Control-Allow-Origin"), "https://example.com")
            XCTAssertEqual(response.headers.first(name: "Vary"), "Origin")
        }
    }

    func testOptionsRequestShortCircuits() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(CORSMiddleware())
        app.get("cors") { _ in "ok" }

        try await app.testing().test(.OPTIONS, "cors", beforeRequest: { req in
            req.headers.replaceOrAdd(name: "Origin", value: "https://example.com")
        }) { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "Access-Control-Allow-Origin"), "https://example.com")
        }
    }
}
