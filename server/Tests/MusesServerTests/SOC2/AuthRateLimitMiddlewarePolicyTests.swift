import Foundation
import XCTest
import XCTVapor
@testable import MusesServer

final class AuthRateLimitMiddlewarePolicyTests: XCTestCase {
    private struct ProbePayload: Content {
        let ok: Bool
    }

    private func makeApp(middleware: AuthRateLimitMiddleware) -> Application {
        let app = Application(.testing)
        app.middleware.use(middleware)
        app.get("auth", "login") { _ in ProbePayload(ok: true) }
        app.get("auth", "verify") { _ in ProbePayload(ok: true) }
        return app
    }

    func testParsePoliciesParsesValidEntries() {
        let parsed = AuthRateLimitMiddleware.parsePolicies("/auth/login=3/60,/auth/verify=2/30")

        XCTAssertEqual(parsed["/auth/login"], .init(maxRequests: 3, windowSeconds: 60))
        XCTAssertEqual(parsed["/auth/verify"], .init(maxRequests: 2, windowSeconds: 30))
        XCTAssertEqual(parsed.count, 2)
    }

    func testParsePoliciesSupportsPrefixEntries() {
        let parsed = AuthRateLimitMiddleware.parsePolicies("/auth/*=5/120")

        XCTAssertEqual(parsed["/auth/*"], .init(maxRequests: 5, windowSeconds: 120))
        XCTAssertEqual(parsed.count, 1)
    }

    func testParsePoliciesNormalizesMissingLeadingSlashAndTrailingSlash() {
        let parsed = AuthRateLimitMiddleware.parsePolicies(" auth/login/=3/60 , auth/reset/*=2/120 ")

        XCTAssertEqual(parsed["/auth/login"], .init(maxRequests: 3, windowSeconds: 60))
        XCTAssertEqual(parsed["/auth/reset/*"], .init(maxRequests: 2, windowSeconds: 120))
        XCTAssertEqual(parsed.count, 2)
    }

    func testParsePoliciesSkipsInvalidWildcardOnlyPathEntries() {
        let parsed = AuthRateLimitMiddleware.parsePolicies("*=3/60,/auth/login=2/60")

        XCTAssertNil(parsed["/*"])
        XCTAssertEqual(parsed["/auth/login"], .init(maxRequests: 2, windowSeconds: 60))
        XCTAssertEqual(parsed.count, 1)
    }

    func testParsePoliciesSupportsMethodSpecificExactAndPrefixEntries() {
        let parsed = AuthRateLimitMiddleware.parsePolicies("POST:/auth/login=1/60, GET:auth/login/*=2/120")

        XCTAssertEqual(parsed["POST:/auth/login"], .init(maxRequests: 1, windowSeconds: 60))
        XCTAssertEqual(parsed["GET:/auth/login/*"], .init(maxRequests: 2, windowSeconds: 120))
        XCTAssertEqual(parsed.count, 2)
    }

    func testParsePoliciesTreatsInvalidMethodPrefixAsPath() {
        let parsed = AuthRateLimitMiddleware.parsePolicies("P0ST:/auth/login=1/60")

        XCTAssertEqual(parsed["/P0ST:/auth/login"], .init(maxRequests: 1, windowSeconds: 60))
        XCTAssertEqual(parsed.count, 1)
    }

    func testParsePoliciesNormalizesMethodTokenCaseAndWhitespace() {
        let parsed = AuthRateLimitMiddleware.parsePolicies("  post : auth/login = 1/60 , get : /auth/login/* = 2/60 ")

        XCTAssertEqual(parsed["POST:/auth/login"], .init(maxRequests: 1, windowSeconds: 60))
        XCTAssertEqual(parsed["GET:/auth/login/*"], .init(maxRequests: 2, windowSeconds: 60))
        XCTAssertEqual(parsed.count, 2)
    }

    func testParsePoliciesIgnoresMalformedEntries() {
        let parsed = AuthRateLimitMiddleware.parsePolicies("missing-separator,/auth/login=bad,/auth/verify=0/60,/auth/reset=2/-1,/auth/ok=2/60")

        XCTAssertNil(parsed["missing-separator"])
        XCTAssertNil(parsed["/auth/login"])
        XCTAssertNil(parsed["/auth/verify"])
        XCTAssertNil(parsed["/auth/reset"])
        XCTAssertEqual(parsed["/auth/ok"], .init(maxRequests: 2, windowSeconds: 60))
        XCTAssertEqual(parsed.count, 1)
    }

    func testMiddlewareAllowsWithinDefaultLimitAndSetsHeaders() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 2,
            windowSeconds: 60,
            pathPolicies: [:]
        )
        let app = makeApp(middleware: middleware)
        defer { app.shutdown() }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "1")
            XCTAssertNotNil(response.headers.first(name: "X-Auth-RateLimit-Reset"))
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
            XCTAssertNotNil(response.headers.first(name: "X-Auth-RateLimit-Reset"))
        })
    }

    func testMiddlewareBlocksAfterDefaultLimitAndReturns429Payload() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 1,
            windowSeconds: 60,
            pathPolicies: [:]
        )
        let app = makeApp(middleware: middleware)
        defer { app.shutdown() }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
            XCTAssertNotNil(response.headers.first(name: "X-Auth-RateLimit-Reset"))
            XCTAssertNotNil(response.headers.first(name: "Retry-After"))
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "auth_rate_limit_exceeded")
        })
    }

    func testExactPathPolicyOverridesDefault() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "/auth/login": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = makeApp(middleware: middleware)
        defer { app.shutdown() }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "9")
        })
    }

    func testPrefixPathPolicyAppliesToMultipleEndpoints() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "/auth/*": .init(maxRequests: 2, windowSeconds: 60)
            ]
        )
        let app = makeApp(middleware: middleware)
        defer { app.shutdown() }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "1")
        })

        try await app.testing().test(.GET, "auth/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "1")
        })
    }

    func testPrefixPolicyWithSlashWildcardDoesNotMatchSiblingPrefixLookalike() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "/auth/login/*": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.get("auth", "login", ":step") { _ in ProbePayload(ok: true) }
        app.get("auth", "login-helper") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.GET, "auth/login/step-1", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login-helper", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "9")
        })
    }

    func testLongestPrefixPolicyWinsWhenMultiplePrefixPoliciesMatch() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "/auth/*": .init(maxRequests: 3, windowSeconds: 60),
                "/auth/signup/*": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.get("auth", "signup", "verify") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.GET, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testSegmentPrefixPolicyAlsoMatchesBasePath() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "/auth/login/*": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.get("auth", "login") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testExactPathPolicyMatchesTrailingSlashRequest() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "/auth/login": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = makeApp(middleware: middleware)
        defer { app.shutdown() }

        try await app.testing().test(.GET, "auth/login/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.GET, "auth/login/", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testMethodSpecificExactPolicyAppliesOnlyToMatchingMethod() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "POST:/auth/login": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.post("auth", "login") { _ in ProbePayload(ok: true) }
        app.get("auth", "login") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "9")
        })
    }

    func testMethodSpecificPrefixPolicyAppliesOnlyToMatchingMethod() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "POST:/auth/signup/*": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.post("auth", "signup", "start") { _ in ProbePayload(ok: true) }
        app.get("auth", "signup", "start") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.POST, "auth/signup/start", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/signup/start", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })

        try await app.testing().test(.GET, "auth/signup/start", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "9")
        })
    }

    func testMethodSpecificPolicyTakesPrecedenceOverMethodAgnosticPolicy() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "/auth/login": .init(maxRequests: 3, windowSeconds: 60),
                "POST:/auth/login": .init(maxRequests: 1, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.post("auth", "login") { _ in ProbePayload(ok: true) }
        app.get("auth", "login") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "2")
        })
    }

    func testMostSpecificMethodPrefixPolicyWins() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "POST:/auth/*": .init(maxRequests: 3, windowSeconds: 60),
                "POST:/auth/signup/*": .init(maxRequests: 1, windowSeconds: 60),
                "/auth/signup/*": .init(maxRequests: 8, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.post("auth", "signup", "verify") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.POST, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testMethodSpecificExactPolicyUsesNormalizedPathFromTrailingSlashEntry() async throws {
        let parsed = AuthRateLimitMiddleware.parsePolicies("POST:/auth/login/=1/60")
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: parsed
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.post("auth", "login") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.POST, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testMethodAgnosticPrefixFallbackAppliesWhenMethodSpecificMissing() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "POST:/auth/login": .init(maxRequests: 1, windowSeconds: 60),
                "/auth/*": .init(maxRequests: 2, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.delete("auth", "login") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.DELETE, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "1")
        })

        try await app.testing().test(.DELETE, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "0")
        })

        try await app.testing().test(.DELETE, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
        })
    }

    func testMethodSpecificPrefixFallsBackToMethodAgnosticPrefixForOtherMethods() async throws {
        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60,
            pathPolicies: [
                "POST:/auth/signup/*": .init(maxRequests: 1, windowSeconds: 60),
                "/auth/signup/*": .init(maxRequests: 3, windowSeconds: 60)
            ]
        )
        let app = Application(.testing)
        defer { app.shutdown() }
        app.middleware.use(middleware)
        app.patch("auth", "signup", "verify") { _ in ProbePayload(ok: true) }

        try await app.testing().test(.PATCH, "auth/signup/verify", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.headers.first(name: "X-Auth-RateLimit-Remaining"), "2")
        })
    }

    func testStoreEvaluateReturnsResetAndRemaining() async {
        let store = AuthRateLimitStore()
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let first = await store.evaluate(
            key: "ip|/auth/login",
            maxRequests: 3,
            windowSeconds: 60,
            now: now
        )
        XCTAssertTrue(first.allowed)
        XCTAssertEqual(first.remaining, 2)
        XCTAssertEqual(first.resetAt.timeIntervalSince1970, now.addingTimeInterval(60).timeIntervalSince1970, accuracy: 0.001)

        let second = await store.evaluate(
            key: "ip|/auth/login",
            maxRequests: 3,
            windowSeconds: 60,
            now: now.addingTimeInterval(1)
        )
        XCTAssertTrue(second.allowed)
        XCTAssertEqual(second.remaining, 1)

        let third = await store.evaluate(
            key: "ip|/auth/login",
            maxRequests: 3,
            windowSeconds: 60,
            now: now.addingTimeInterval(2)
        )
        XCTAssertTrue(third.allowed)
        XCTAssertEqual(third.remaining, 0)

        let blocked = await store.evaluate(
            key: "ip|/auth/login",
            maxRequests: 3,
            windowSeconds: 60,
            now: now.addingTimeInterval(3)
        )
        XCTAssertFalse(blocked.allowed)
        XCTAssertEqual(blocked.remaining, 0)
    }
}
