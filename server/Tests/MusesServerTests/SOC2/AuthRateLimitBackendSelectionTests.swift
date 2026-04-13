import XCTest
import XCTVapor
import Logging
@testable import MusesServer

final class AuthRateLimitBackendSelectionTests: XCTestCase {
    override func tearDown() {
        unsetenv("AUTH_RATE_LIMIT_BACKEND")
        unsetenv("AUTH_RATE_LIMIT_REDIS_URL")
        unsetenv("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX")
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

    func testConfiguredBackendDefaultsToInMemoryForWhitespaceInput() {
        XCTAssertEqual(AuthRateLimitBackendSelector.configuredBackend("   "), .inMemory)
    }

    func testRedisConfigurationIsNilForWhitespaceURL() {
        let config = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "   ",
            keyPrefix: "ignored"
        )

        XCTAssertNil(config)
    }

    func testRedisConfigurationIsNilWithoutURL() {
        unsetenv("AUTH_RATE_LIMIT_REDIS_URL")
        let config = AuthRateLimitRedisConfiguration.fromEnvironment()
        XCTAssertNil(config)
    }

    func testRedisConfigurationUsesDefaultPrefixWhenUnset() {
        let config = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            keyPrefix: nil
        )

        XCTAssertEqual(config?.url, "redis://localhost:6379/0")
        XCTAssertEqual(config?.keyPrefix, AuthRateLimitRedisConfiguration.defaultKeyPrefix)
    }

    func testRedisConfigurationTrimsPrefixAndURL() {
        let config = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "  redis://cache.internal:6379/2  ",
            keyPrefix: "  prod:auth:limit  "
        )

        XCTAssertEqual(config?.url, "redis://cache.internal:6379/2")
        XCTAssertEqual(config?.keyPrefix, "prod:auth:limit")
    }

    func testRedisConfigurationFallsBackToDefaultPrefixForWhitespaceValue() {
        let config = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/5",
            keyPrefix: "   "
        )

        XCTAssertEqual(config?.keyPrefix, AuthRateLimitRedisConfiguration.defaultKeyPrefix)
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

    func testMakeStoreFallsBackToInMemoryWhenRedisMissingURL() async {
        setenv("AUTH_RATE_LIMIT_BACKEND", "redis", 1)
        unsetenv("AUTH_RATE_LIMIT_REDIS_URL")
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

    func testMakeStoreUsesDeferredRedisStoreWhenConfigPresent() async {
        setenv("AUTH_RATE_LIMIT_BACKEND", "redis", 1)
        setenv("AUTH_RATE_LIMIT_REDIS_URL", "redis://localhost:6379/0", 1)
        setenv("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX", "test:auth:rl", 1)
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

    func testDeferredRedisStoreWithSamePrefixSharesBudgetForSameRawKey() async {
        let sharedFallback = AuthRateLimitStore()
        let storeA = RedisDeferredAuthRateLimitStore(
            keyPrefix: "tenant:a",
            fallback: sharedFallback
        )
        let storeB = RedisDeferredAuthRateLimitStore(
            keyPrefix: "tenant:a",
            fallback: sharedFallback
        )

        let first = await storeA.evaluate(
            key: "10.0.0.1|/auth/login",
            maxRequests: 1,
            windowSeconds: 60,
            now: Date()
        )
        let second = await storeB.evaluate(
            key: "10.0.0.1|/auth/login",
            maxRequests: 1,
            windowSeconds: 60,
            now: Date()
        )

        XCTAssertTrue(first.allowed)
        XCTAssertFalse(second.allowed)
    }

    func testDeferredRedisStoreWithDifferentPrefixIsolatesBudgetForSameRawKey() async {
        let sharedFallback = AuthRateLimitStore()
        let storeA = RedisDeferredAuthRateLimitStore(
            keyPrefix: "tenant:a",
            fallback: sharedFallback
        )
        let storeB = RedisDeferredAuthRateLimitStore(
            keyPrefix: "tenant:b",
            fallback: sharedFallback
        )

        let first = await storeA.evaluate(
            key: "10.0.0.1|/auth/login",
            maxRequests: 1,
            windowSeconds: 60,
            now: Date()
        )
        let second = await storeB.evaluate(
            key: "10.0.0.1|/auth/login",
            maxRequests: 1,
            windowSeconds: 60,
            now: Date()
        )

        XCTAssertTrue(first.allowed)
        XCTAssertTrue(second.allowed)
    }

    func testMiddlewareDefaultInitializerUsesBackendSelectorWithoutCrash() async throws {
        setenv("AUTH_RATE_LIMIT_BACKEND", "redis", 1)
        setenv("AUTH_RATE_LIMIT_REDIS_URL", "redis://localhost:6379/0", 1)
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
        setenv("AUTH_RATE_LIMIT_REDIS_URL", "redis://localhost:6379/0", 1)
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
