import XCTest
import XCTVapor
@testable import MusesServer

final class GlobalRateLimitMiddlewareConfigTests: XCTestCase {
    override func tearDown() {
        unsetenv("GLOBAL_RATE_LIMIT_ENABLED")
        unsetenv("GLOBAL_RATE_LIMIT_PER_WINDOW")
        unsetenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS")
        unsetenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS")
        unsetenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE")
        unsetenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR")
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")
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


    func testDefaultSubjectModeUsesForwardedHeaderWhenTrusted() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        unsetenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE")
        setenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.10"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.11"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })
    }

    func testForwardedHeaderIgnoredWhenTrustDisabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE", "actorThenForwarded", 1)
        setenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "false", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.20"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.21"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testRemoteOnlySubjectModeIgnoresForwardedHeader() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE", "remote_only", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.30"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.31"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }


    func testForwardedHeaderUsesFirstIPWhenCommaSeparated() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.40, 198.51.100.41"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.40"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }


    func testExemptRouteDoesNotEmitBypassHeaderByDefault() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS")

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
        })
    }

    func testExemptRouteEmitsBypassHeaderWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testBypassHeaderNotEmittedOnNonExemptPath() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
        })
    }

    func testDisabledGlobalLimiterNeverEmitsBypassHeaderEvenWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "false", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testExemptRouteTrailingSlashStillEmitsBypassHeaderWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "health/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testWildcardExemptRouteEmitsBypassHeaderWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/compliance*", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "compliance/status", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "compliance/status", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testNonExempt429IncludesRetryAfterAndNoBypassHeaderWhenBypassEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "rate_limit_exceeded")
        })
    }

    func testInvalidExemptConfigDoesNotEmitBypassHeaderEvenWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "*", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
        })
    }

    func testBypassHeaderEmissionDoesNotAffectForwardedSubjectSelection() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)
        unsetenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE")

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", headers: ["X-Forwarded-For": "198.51.100.91"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.91"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "limited", headers: ["X-Forwarded-For": "198.51.100.91"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
        })
    }

    func testExemptPathDoesNotEmitBypassReasonHeaderByDefault() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass-Reason"))
        })
    }

    func testExemptPathEmitsBypassReasonHeaderWhenEnabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), "true")
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass-Reason"), "exempt_path")
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testBypassReasonNotEmittedWhenBypassHeaderDisabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "false", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass-Reason"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testNonExemptPathNeverEmitsBypassReasonHeader() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass-Reason"))
            XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass-Reason"))
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "rate_limit_exceeded")
        })
    }

    func testBypassReasonHeaderNotEmittedWhenLimiterDisabled() async throws {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "false", 1)
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let app = makeApp()
        defer { app.shutdown() }

        try await app.testing().test(.GET, "health", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass-Reason"))
            XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
        })
    }

    func testExemptPathBypassHeaderMatrixIsDeterministic() async throws {
        struct Scenario {
            let emitBypass: String
            let emitReason: String
            let expectedBypass: String?
            let expectedReason: String?
        }

        let scenarios: [Scenario] = [
            .init(emitBypass: "false", emitReason: "false", expectedBypass: nil, expectedReason: nil),
            .init(emitBypass: "true", emitReason: "false", expectedBypass: "true", expectedReason: nil),
            .init(emitBypass: "false", emitReason: "true", expectedBypass: nil, expectedReason: nil),
            .init(emitBypass: "true", emitReason: "true", expectedBypass: "true", expectedReason: "exempt_path")
        ]

        for scenario in scenarios {
            setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
            setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
            setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
            setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
            setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", scenario.emitBypass, 1)
            setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", scenario.emitReason, 1)

            let app = makeApp()
            defer { app.shutdown() }

            try await app.testing().test(.GET, "health", afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass"), scenario.expectedBypass)
                XCTAssertEqual(response.headers.first(name: "X-RateLimit-Bypass-Reason"), scenario.expectedReason)
                XCTAssertNil(response.headers.first(name: "X-RateLimit-Remaining"))
            })
        }
    }

    func testNonExemptPathBypassHeaderMatrixNeverLeaksBypassHeaders() async throws {
        struct Scenario {
            let emitBypass: String
            let emitReason: String
        }

        let scenarios: [Scenario] = [
            .init(emitBypass: "false", emitReason: "false"),
            .init(emitBypass: "true", emitReason: "false"),
            .init(emitBypass: "false", emitReason: "true"),
            .init(emitBypass: "true", emitReason: "true")
        ]

        for scenario in scenarios {
            setenv("GLOBAL_RATE_LIMIT_ENABLED", "true", 1)
            setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "1", 1)
            setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
            setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health", 1)
            setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", scenario.emitBypass, 1)
            setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", scenario.emitReason, 1)

            let app = makeApp()
            defer { app.shutdown() }

            try await app.testing().test(.GET, "limited", afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass"))
                XCTAssertNil(response.headers.first(name: "X-RateLimit-Bypass-Reason"))
                XCTAssertEqual(response.headers.first(name: "X-RateLimit-Remaining"), "0")
            })
        }
    }

}
