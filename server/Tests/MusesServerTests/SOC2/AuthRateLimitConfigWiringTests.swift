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
        unsetenv("AUTH_RATE_LIMIT_KEY_MODE")
        unsetenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR")
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")
        unsetenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS")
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

    func testPathOnlyKeyModeSharesBudgetAcrossMethodsForSamePath() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "path_only", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.post("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "auth_rate_limit_exceeded")
        })
    }

    func testMethodAndPathKeyModeSplitsBudgetAcrossMethodsForSamePath() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "methodAndPath", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.post("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testMethodAndPathKeyModeStillSharesBudgetWithinSameMethod() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "method_path", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.post("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.POST, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
        })
    }

    func testUnknownKeyModeFallsBackToPathOnlyBehavior() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "futureModeMaybe", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.post("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testMethodAndPathModePreservesPolicyHeaderShape() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "methodAndPath", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.post("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })
    }

    func testSubjectOnlyKeyModeSharesBudgetAcrossDifferentAuthPaths() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subject_only", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.get("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "auth_rate_limit_exceeded")
        })
    }

    func testSubjectOnlyKeyModeSharesBudgetAcrossMethodsAndPaths() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "2", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subjectOnly", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.post("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "1")
        })

        try await app.testing().test(.POST, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testSubjectOnlyKeyModeStillRespectsExemptRoutes() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subject", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.get("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })
    }

    func testSubjectOnlyKeyModeWithPolicyHeadersKeepsHeaderShapeStable() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subjectOnly", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.get("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "default")
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "default")
        })
    }

    func testUnknownKeyModeDoesNotAccidentallyEnableSubjectOnlyBehavior() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subjectish", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.get("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })
    }

    func testSubjectOnlyModeDoesNotBypassMethodSpecificPolicyLimits() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subjectOnly", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "POST:/auth/login=1/60", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.post("auth", "login") { _ in ["ok": true] }
        app.get("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "9")
        })
    }

    func testSubjectOnlyModeKeepsExemptRouteNonMutatingForBudget() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subjectOnly", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }
        app.get("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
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

    func testPolicyHeadersRemainAbsentByDefault() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "2", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/login=1/60,/auth/*=2/60", 1)
        unsetenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS")

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Policy"))
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"))
        })
    }

    func testEnabledPolicyHeadersShowExactPolicySource() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "5", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/login=1/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "exact")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/login")
        })
    }

    func testEnabledPolicyHeadersShowPrefixPolicySource() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "5", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/*=1/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/*")
        })
    }

    func testEnabledPolicyHeadersPreferMostSpecificPrefixMatch() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "5", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/*=5/60,/auth/signup/*=1/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "signup", "verify") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/signup/*")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/signup/*")
        })
    }

    func testMethodSpecificExactPolicyEmitsMethodQualifiedPolicyPath() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "POST:/auth/login=1/60,/auth/login=5/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.post("auth", "login") { _ in ["ok": true] }
        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "exact")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "POST:/auth/login")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "exact")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/login")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "4")
        })
    }

    func testMethodSpecificPrefixPolicyEmitsMethodQualifiedPolicyPath() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "POST:/auth/signup/*=1/60,/auth/signup/*=5/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.post("auth", "signup", "verify") { _ in ["ok": true] }
        app.get("auth", "signup", "verify") { _ in ["ok": true] }

        try await app.testing().test(.POST, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "POST:/auth/signup/*")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/signup/*")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "4")
        })
    }

    func testMethodAgnosticHeaderPathUsedWhenMethodSpecificRuleMissing() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "POST:/auth/login=1/60,/auth/login=4/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.put("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.PUT, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "exact")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/login")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "3")
        })
    }

    func testMethodAgnosticPrefixHeaderPathUsedWhenMethodSpecificPrefixMissing() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "POST:/auth/signup/*=1/60,/auth/signup/*=3/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.patch("auth", "signup", "verify") { _ in ["ok": true] }

        try await app.testing().test(.PATCH, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/signup/*")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "2")
        })
    }

    func testMostSpecificMethodPrefixPolicyHeaderPathWins() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "POST:/auth/*=3/60,POST:/auth/signup/*=1/60,/auth/signup/*=7/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.post("auth", "signup", "verify") { _ in ["ok": true] }

        try await app.testing().test(.POST, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "POST:/auth/signup/*")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })
    }

    func testMethodPolicyParsingAcceptsLowercaseMethodAndWhitespaceInConfigString() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", " post : /auth/login = 1/60 , /auth/login = 4/60 ", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.post("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "POST:/auth/login")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })
    }

    func testSegmentWildcardPolicyDoesNotLeakToSiblingPrefixRoute() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "10", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/login/*=1/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login", ":flow") { _ in ["ok": true] }
        app.get("auth", "login-helper") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login/otp", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "prefix")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/login/*")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login-helper", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "9")
        })
    }

    func testEnabledPolicyHeadersShowDefaultPolicySource() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "2", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/resend=1/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "default")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "default")
        })
    }

    func testEnabledPolicyHeadersShowExemptPolicySource() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/login", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        if let middleware = configuredMiddlewareIfEnabled() {
            app.middleware.use(middleware)
        }

        app.get("auth", "login") { _ in ["ok": true] }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "exempt")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/login")
            XCTAssertNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
        })
    }

    func testEnabledPolicyHeadersOnThrottledResponseRetainPayloadContract() async throws {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "1", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "60", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/login=1/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)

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
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy"), "exact")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Policy-Path"), "/auth/login")
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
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
