import XCTest
@testable import MusesServer

final class AppConfigGlobalRateLimitTests: XCTestCase {
    override func tearDown() {
        unsetenv("GLOBAL_RATE_LIMIT_ENABLED")
        unsetenv("GLOBAL_RATE_LIMIT_PER_WINDOW")
        unsetenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS")
        unsetenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS")
        unsetenv("GLOBAL_RATE_LIMIT_BACKEND")
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_URL")
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX")
        super.tearDown()
    }

    func testGlobalRateLimitDefaultsWhenUnset() {
        unsetenv("GLOBAL_RATE_LIMIT_ENABLED")
        unsetenv("GLOBAL_RATE_LIMIT_PER_WINDOW")
        unsetenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS")
        unsetenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS")
        unsetenv("GLOBAL_RATE_LIMIT_BACKEND")
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_URL")
        unsetenv("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX")

        XCTAssertTrue(AppConfig.RateLimit.enabled)
        XCTAssertEqual(AppConfig.RateLimit.defaultLimitPerWindow, 120)
        XCTAssertEqual(AppConfig.RateLimit.defaultWindowSeconds, 60)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/health"])
        XCTAssertEqual(AppConfig.RateLimit.backend, "in_memory")
        XCTAssertNil(AppConfig.RateLimit.redisURL)
        XCTAssertEqual(AppConfig.RateLimit.redisKeyPrefix, "muses:global:ratelimit")
    }

    func testGlobalRateLimitEnabledParsesBooleanValues() {
        setenv("GLOBAL_RATE_LIMIT_ENABLED", "false", 1)
        XCTAssertFalse(AppConfig.RateLimit.enabled)

        setenv("GLOBAL_RATE_LIMIT_ENABLED", "0", 1)
        XCTAssertFalse(AppConfig.RateLimit.enabled)

        setenv("GLOBAL_RATE_LIMIT_ENABLED", "yes", 1)
        XCTAssertTrue(AppConfig.RateLimit.enabled)
    }

    func testGlobalRateLimitNumericConfigClampsToMinimum() {
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "0", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "0", 1)

        XCTAssertEqual(AppConfig.RateLimit.defaultLimitPerWindow, 1)
        XCTAssertEqual(AppConfig.RateLimit.defaultWindowSeconds, 1)
    }

    func testGlobalRateLimitNumericConfigFallsBackForInvalidValues() {
        setenv("GLOBAL_RATE_LIMIT_PER_WINDOW", "abc", 1)
        setenv("GLOBAL_RATE_LIMIT_WINDOW_SECONDS", "def", 1)

        XCTAssertEqual(AppConfig.RateLimit.defaultLimitPerWindow, 120)
        XCTAssertEqual(AppConfig.RateLimit.defaultWindowSeconds, 60)
    }

    func testGlobalRateLimitExemptPathsParsesAndTrimsValues() {
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "  /health,/compliance/*, /operations/health  ", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/health", "/compliance/*", "/operations/health"])
    }

    func testGlobalRateLimitExemptPathsFallsBackToHealthForEmptyConfig() {
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "   ", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/health"])

        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", " , , ", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/health"])
    }

    func testGlobalRateLimitBackendAndRedisConfigTrimValues() {
        setenv("GLOBAL_RATE_LIMIT_BACKEND", "  redis  ", 1)
        setenv("GLOBAL_RATE_LIMIT_REDIS_URL", "  redis://localhost:6379/0  ", 1)
        setenv("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX", "  prod:global  ", 1)

        XCTAssertEqual(AppConfig.RateLimit.backend, "redis")
        XCTAssertEqual(AppConfig.RateLimit.redisURL, "redis://localhost:6379/0")
        XCTAssertEqual(AppConfig.RateLimit.redisKeyPrefix, "prod:global")
    }

    func testGlobalRateLimitRedisKeyPrefixDefaultsForBlank() {
        setenv("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX", "   ", 1)
        XCTAssertEqual(AppConfig.RateLimit.redisKeyPrefix, "muses:global:ratelimit")
    }

    func testGlobalRateLimitExemptPathsNormalizesMissingLeadingSlashAndTrailingSlash() {
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "health, /compliance/status/, profile/* ", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/health", "/compliance/status", "/profile*"])
    }

    func testGlobalRateLimitExemptPathsSkipsInvalidWildcardOnlyEntry() {
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "*, /health", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/health"])
    }

    func testGlobalRateLimitExemptPathsDeduplicatesEntriesAfterNormalization() {
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/health,/health/,health,/health/*,/health/*", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/health", "/health*"])
    }


    func testGlobalRateLimitExemptPathsPreserveFirstSeenOrder() {
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "/b,/a,/b,/c", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/b", "/a", "/c"])
    }

    func testGlobalRateLimitExemptPathsNormalizePrefixEntriesWithMissingSlash() {
        setenv("GLOBAL_RATE_LIMIT_EXEMPT_PATHS", "compliance*,operations/*", 1)
        XCTAssertEqual(AppConfig.RateLimit.exemptPaths, ["/compliance*", "/operations*"])
    }

}
