import XCTest
import XCTVapor
@testable import MusesServer

final class AuthRateLimitConfigWiringTests: XCTestCase {
    override func tearDown() {
        unsetenv("AUTH_RATE_LIMIT_ENABLED")
        unsetenv("AUTH_RATE_LIMIT_MAX_REQUESTS")
        unsetenv("AUTH_RATE_LIMIT_WINDOW_SECONDS")
        unsetenv("AUTH_RATE_LIMIT_POLICIES")
        unsetenv("AUTH_RATE_LIMIT_EXEMPT_PATHS")
        unsetenv("AUTH_RATE_LIMIT_PROFILE")
        unsetenv("AUTH_RATE_LIMIT_BACKEND")
        unsetenv("AUTH_RATE_LIMIT_REDIS_URL")
        unsetenv("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX")
        unsetenv("AUTH_RATE_LIMIT_SUBJECT_MODE")
        unsetenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR")
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")
        super.tearDown()
    }

    private func configuredMiddlewareIfEnabled() -> AuthRateLimitMiddleware? {
        guard AppConfig.Auth.RateLimit.enabled else {
            return nil
        }

        return AuthRateLimitMiddleware(
            store: AuthRateLimitBackendSelector.makeStore(logger: .init(label: "auth.rate-limit.config.tests")),
            maxRequests: AppConfig.Auth.RateLimit.maxRequests,
            windowSeconds: AppConfig.Auth.RateLimit.windowSeconds,
            pathPolicies: AuthRateLimitMiddleware.parsePolicies(AppConfig.Auth.RateLimit.effectivePoliciesRaw)
        )
    }

    func testDisabledConfigDoesNotApplyLimiterMiddleware() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "false", 1)
        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })
    }

    func testEnabledConfigAppliesLimiterMiddleware() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "auth_rate_limit_exceeded")
        })
    }

    func testEnabledConfigSupportsPolicyOverride() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/login=2/60", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })
        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })
        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testEnabledConservativeProfileAppliesDefaultPolicyForLogin() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_PROFILE", "conservative", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "100", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        for _ in 0..<8 {
            try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
            })
        }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testEnabledStrictProfileAppliesStricterPolicyForLogin() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_PROFILE", "strict", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "100", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        for _ in 0..<4 {
            try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
            })
        }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }


    func testRemoteOnlySubjectModeIgnoresForwardedHeader() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "remote_only", 1)
        setenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.10"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.11"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testForwardedSubjectModeUsesForwardedHeaderWhenTrusted() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "forwarded", 1)
        setenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.20"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.21"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })
    }

    func testForwardedSubjectModeIgnoredWhenTrustDisabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "forwarded", 1)
        setenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "false", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.30"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.31"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }


    func testForwardedSubjectModeUsesFirstIPWhenHeaderIsCommaSeparated() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "forwarded", 1)
        setenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.40, 198.51.100.41"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "auth/login", headers: ["X-Forwarded-For": "198.51.100.40"], afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }


    func testExemptAuthPathBypassesLimiterWhenEnabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })
    }

    func testExemptPrefixAuthPathBypassesNestedRoute() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/*", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })
    }

    func testNonExemptAuthPathStillRateLimitedWhenExemptListInvalid() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "*", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }


    func testExemptPathDoesNotEmitBypassHeaderByDefault() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS")

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
        })
    }

    func testExemptPathEmitsBypassHeaderWhenEnabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass"), "true")
        })
    }

    func testNonExemptPathNeverEmitsBypassHeader() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/resend", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
        })
    }


    func testPrefixExemptRouteEmitsBypassHeaderWhenEnabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/*", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })
    }

    func testExactExemptRouteMatchesTrailingSlashForBypassHeader() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass"), "true")
        })

        try await app.testing().test(.GET, "auth/login/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass"), "true")
        })
    }

    func testBypassHeaderNotEmittedWhenLimiterDisabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "false", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"))
        })
    }

    func testExemptPathDoesNotEmitBypassReasonHeaderByDefault() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass"), "true")
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"))
        })
    }

    func testExemptPathEmitsBypassReasonHeaderWhenEnabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass"), "true")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"), "exempt_path")
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })
    }

    func testExemptPathDoesNotEmitBypassReasonWhenBypassHeaderDisabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "false", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })
    }

    func testNonExemptPathNeverEmitsBypassReasonHeader() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/resend", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"))
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"))
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "auth_rate_limit_exceeded")
        })
    }

    func testBypassReasonHeaderNotEmittedWhenLimiterDisabled() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "false", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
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
            setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
            setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
            setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
            setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
            setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", scenario.emitBypass, 1)
            setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", scenario.emitReason, 1)

            let app = Application(.testing)
            defer { app.shutdown() }

            if let middleware = configuredMiddlewareIfEnabled() {
                app.middleware.use(middleware)
            }

            app.get("auth", "login") { _ in ["ok": true] }

            try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass"), scenario.expectedBypass)
                XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"), scenario.expectedReason)
                XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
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
            setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
            setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
            setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
            setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/resend", 1)
            setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", scenario.emitBypass, 1)
            setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", scenario.emitReason, 1)

            let app = Application(.testing)
            defer { app.shutdown() }

            if let middleware = configuredMiddlewareIfEnabled() {
                app.middleware.use(middleware)
            }

            app.get("auth", "login") { _ in ["ok": true] }

            try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass"))
                XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Bypass-Reason"))
                XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
            })
        }
    }

}
