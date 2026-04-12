import XCTest
import XCTVapor
import Logging
@testable import MusesServer

final class AuthRateLimitBackendSelectionTests: XCTestCase {
    override func tearDown() {
        unsetenv("AUTH_RATE_LIMIT_BACKEND")
        super.tearDown()
    }

    func testConfiguredBackendDefaultsToInMemoryWhenUnset() {
        unsetenv("AUTH_RATE_LIMIT_BACKEND")
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend(), .inMemory)
    }

    func testConfiguredBackendSupportsInMemoryAliases() {
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend("in_memory"), .inMemory)
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend("inmemory"), .inMemory)
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend("memory"), .inMemory)
    }

    func testConfiguredBackendSupportsRedisLiteral() {
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend("redis"), .redis)
    }

    func testConfiguredBackendFallsBackForUnknownValues() {
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend("something-else"), .inMemory)
    }

    func testConfiguredBackendTrimsAndLowercasesRawValue() {
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend("  ReDiS  "), .redis)
    }

    func testMakeStoreReturnsStoreForInMemoryBackend() async {
        setenv("AUTH_RATE_LIMIT_BACKEND", "in_memory", 1)
        let logger = Logger(label: "auth.rate-limit.tests")
        let store = AuthRateLimitBackendSelector.makeStore(logger: logger)

        let decision = await store.evaluate(
            key: "ip|/auth/login",
            maxRequests: 1,
            windowSeconds: 60
        )
        XCTAssertTrue(decision.allowed)
        XCTAssertEqual(decision.remaining, 0)
    }

    func testMakeStoreFallsBackWhenRedisBackendRequested() async {
        setenv("AUTH_RATE_LIMIT_BACKEND", "redis", 1)
        let logger = Logger(label: "auth.rate-limit.tests")
        let store = AuthRateLimitBackendSelector.makeStore(logger: logger)

        let first = await store.evaluate(
            key: "ip|/auth/login",
            maxRequests: 1,
            windowSeconds: 60
        )
        let second = await store.evaluate(
            key: "ip|/auth/login",
            maxRequests: 1,
            windowSeconds: 60
        )

        XCTAssertTrue(first.allowed)
        XCTAssertFalse(second.allowed)
    }

    func testMiddlewareDefaultInitializerUsesBackendSelectorWithoutCrash() async throws {
        setenv("AUTH_RATE_LIMIT_BACKEND", "redis", 1)
        let app = Application(.testing)
        app.middleware.use(AuthRateLimitMiddleware(maxRequests: 1, windowSeconds: 60))
        app.get("auth", "login") { _ in ["ok": true] }
        defer { app.shutdown() }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            XCTAssertNotNil(response.headers.first(name: "X-Auth-RateLimit-Remaining"))
            XCTAssertNotNil(response.headers.first(name: "X-Auth-RateLimit-Reset"))
        })
    }

    func testMiddlewareDefaultInitializerBlocksOnSecondHitWhenRedisConfigured() async throws {
        setenv("AUTH_RATE_LIMIT_BACKEND", "redis", 1)
        let app = Application(.testing)
        app.middleware.use(AuthRateLimitMiddleware(maxRequests: 1, windowSeconds: 60))
        app.get("auth", "login") { _ in ["ok": true] }
        defer { app.shutdown() }

        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
        })
        try await app.testing().test(.GET, "auth/login", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .tooManyRequests)
            let payload = try response.content.decode([String: String].self)
            XCTAssertEqual(payload["error"], "auth_rate_limit_exceeded")
        })
    }
}
