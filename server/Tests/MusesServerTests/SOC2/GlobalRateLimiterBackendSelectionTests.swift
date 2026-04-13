import XCTest
import XCTVapor
import Logging
@testable import MusesServer

final class GlobalRateLimiterBackendSelectionTests: XCTestCase {
    override func tearDown() {
        unsetenv("GLOBAL_RATE_LIMIT_BACKEND")
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_URL")
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX")
        super.tearDown()
    }

    func testConfiguredBackendDefaultsToInMemoryWhenUnset() {
        unsetenv("GLOBAL_RATE_LIMIT_BACKEND")
        XCTAssertEqual(GlobalRateLimiterStoreSelector.configuredBackend(), .inMemory)
    }

    func testConfiguredBackendSupportsInMemoryAliases() {
        XCTAssertEqual(GlobalRateLimiterStoreSelector.configuredBackend("in_memory"), .inMemory)
        XCTAssertEqual(GlobalRateLimiterStoreSelector.configuredBackend("inmemory"), .inMemory)
        XCTAssertEqual(GlobalRateLimiterStoreSelector.configuredBackend("memory"), .inMemory)
    }

    func testConfiguredBackendSupportsRedisLiteral() {
        XCTAssertEqual(GlobalRateLimiterStoreSelector.configuredBackend("redis"), .redis)
    }

    func testConfiguredBackendFallsBackForUnknownValues() {
        XCTAssertEqual(GlobalRateLimiterStoreSelector.configuredBackend("mystery"), .inMemory)
    }

    func testConfiguredBackendTrimsAndLowercasesInput() {
        XCTAssertEqual(GlobalRateLimiterStoreSelector.configuredBackend("  ReDiS  "), .redis)
    }

    func testRedisConfigurationIsNilWhenURLUnset() {
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_URL")
        XCTAssertNil(GlobalRateLimitRedisConfiguration.fromEnvironment())
    }

    func testRedisConfigurationIsNilForWhitespaceURL() {
        let config = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "   ",
            keyPrefix: "ignored"
        )

        XCTAssertNil(config)
    }

    func testRedisConfigurationUsesDefaultPrefixWhenUnset() {
        let config = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            keyPrefix: nil
        )

        XCTAssertEqual(config?.url, "redis://localhost:6379/0")
        XCTAssertEqual(config?.keyPrefix, GlobalRateLimitRedisConfiguration.defaultKeyPrefix)
    }

    func testRedisConfigurationTrimsURLAndPrefix() {
        let config = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "  redis://cache.internal:6379/2  ",
            keyPrefix: "  prod:global:limit  "
        )

        XCTAssertEqual(config?.url, "redis://cache.internal:6379/2")
        XCTAssertEqual(config?.keyPrefix, "prod:global:limit")
    }

    func testRedisConfigurationFallsBackToDefaultPrefixForWhitespacePrefix() {
        let config = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/5",
            keyPrefix: "   "
        )

        XCTAssertEqual(config?.keyPrefix, GlobalRateLimitRedisConfiguration.defaultKeyPrefix)
    }

    func testMakeStoreReturnsInMemoryStoreWhenConfigured() async {
        setenv("GLOBAL_RATE_LIMIT_BACKEND", "in_memory", 1)
        let logger = Logger(label: "global.rate-limit.tests")
        let store = GlobalRateLimiterStoreSelector.makeStore(logger: logger)

        let first = await store.evaluate(
            key: "ip",
            limit: 1,
            windowSeconds: 60,
            now: Date()
        )
        let second = await store.evaluate(
            key: "ip",
            limit: 1,
            windowSeconds: 60,
            now: Date()
        )

        XCTAssertTrue(first.allowed)
        XCTAssertFalse(second.allowed)
    }

    func testMakeStoreFallsBackToInMemoryWhenRedisMissingURL() async {
        setenv("GLOBAL_RATE_LIMIT_BACKEND", "redis", 1)
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_URL")
        let logger = Logger(label: "global.rate-limit.tests")
        let store = GlobalRateLimiterStoreSelector.makeStore(logger: logger)

        let first = await store.evaluate(
            key: "ip",
            limit: 1,
            windowSeconds: 60,
            now: Date()
        )
        let second = await store.evaluate(
            key: "ip",
            limit: 1,
            windowSeconds: 60,
            now: Date()
        )

        XCTAssertTrue(first.allowed)
        XCTAssertFalse(second.allowed)
    }

    func testMakeStoreUsesDeferredRedisWhenConfigPresent() async {
        setenv("GLOBAL_RATE_LIMIT_BACKEND", "redis", 1)
        setenv("GLOBAL_RATE_LIMIT_REDIS_URL", "redis://localhost:6379/0", 1)
        setenv("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX", "test:global:rl", 1)
        let logger = Logger(label: "global.rate-limit.tests")
        let store = GlobalRateLimiterStoreSelector.makeStore(logger: logger)

        let first = await store.evaluate(
            key: "ip",
            limit: 1,
            windowSeconds: 60,
            now: Date()
        )
        let second = await store.evaluate(
            key: "ip",
            limit: 1,
            windowSeconds: 60,
            now: Date()
        )

        XCTAssertTrue(first.allowed)
        XCTAssertFalse(second.allowed)
    }

    func testDeferredRedisStoreWithSamePrefixSharesBudgetForSameRawKey() async {
        let sharedFallback = InMemoryRateLimitStore()
        let storeA = RedisDeferredGlobalRateLimitStore(
            keyPrefix: "tenant:a",
            fallback: sharedFallback
        )
        let storeB = RedisDeferredGlobalRateLimitStore(
            keyPrefix: "tenant:a",
            fallback: sharedFallback
        )

        let now = Date()
        let first = await storeA.evaluate(
            key: "ip:10.0.0.1",
            limit: 1,
            windowSeconds: 60,
            now: now
        )
        let second = await storeB.evaluate(
            key: "ip:10.0.0.1",
            limit: 1,
            windowSeconds: 60,
            now: now
        )

        XCTAssertTrue(first.allowed)
        XCTAssertFalse(second.allowed)
    }

    func testDeferredRedisStoreWithDifferentPrefixIsolatesBudgetForSameRawKey() async {
        let sharedFallback = InMemoryRateLimitStore()
        let storeA = RedisDeferredGlobalRateLimitStore(
            keyPrefix: "tenant:a",
            fallback: sharedFallback
        )
        let storeB = RedisDeferredGlobalRateLimitStore(
            keyPrefix: "tenant:b",
            fallback: sharedFallback
        )

        let now = Date()
        let first = await storeA.evaluate(
            key: "ip:10.0.0.1",
            limit: 1,
            windowSeconds: 60,
            now: now
        )
        let second = await storeB.evaluate(
            key: "ip:10.0.0.1",
            limit: 1,
            windowSeconds: 60,
            now: now
        )

        XCTAssertTrue(first.allowed)
        XCTAssertTrue(second.allowed)
    }

    func testRateLimitHeadersExposeRemainingAndReset() {
        let decision = RateLimitDecision(
            allowed: true,
            remaining: 7,
            resetAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let headers = GlobalRateLimiter.rateLimitHeaders(for: decision)
        XCTAssertEqual(headers.first(name: "X-RateLimit-Remaining"), "7")
        XCTAssertEqual(headers.first(name: "X-RateLimit-Reset"), "1700000000")
    }
}
