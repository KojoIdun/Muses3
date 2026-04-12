import XCTest
import XCTVapor
@testable import MusesServer

final class GlobalRateLimitMiddlewareConfigTests: XCTestCase {
    override func tearDown() {
        unsetenv("GLOBAL_RATE_LIMIT_ENABLED")
        unsetenv("GLOBAL_RATE_LIMIT_PER_WINDOW")
        unsetenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS")
        unsetenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS")
        super.tearDown()
    }

    private func makeApp() -> Application {
        let app = Application(.testing)
        app.middleware.use(GlobalRateLimitMiddleware())
        app.get("health") { _ in ["ok": true] }
        app.get("compliance", "status") { _ in ["ok": true] }
        app.get("limited") { _ in ["ok": true] }
        return app
    }

    func testDisabledGlobalLimiterPassesThroughWithoutHeaders() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "false", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testExemptPathsBypassLimiterEvenWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health,/compliance/*", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "compliance/status", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testNonExemptPathIsRateLimitedWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "rate_limit_exceeded")
        })
    }

    func testExemptPathMatchesEvenWhenRequestHasTrailingSlash() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "health/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testPrefixExemptPathMatchesNestedRoute() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/compliance*", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "compliance/status", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "compliance/status", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }


    func testPrefixExemptDoesNotExemptUnrelatedRoute() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/compliance*", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testRateLimitSubjectIsolatedByForwardedIPHeader() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "203.0.113.1"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "203.0.113.2"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "203.0.113.1"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }


    func testInvalidExemptConfigFallsBackToDefaultHealthOnly() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "*", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })
        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

}
