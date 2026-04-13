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
        unsetenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE")
        unsetenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR")
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")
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
        unsetenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE")
        unsetenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR")
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")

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


    func testGlobalRateLimitSubjectModeDefaultsToActorThenForwarded() {
        unsetenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE")
        XCTAssertEqual(AppConfig.RateLimit.subjectMode, .actorThenForwarded)
    }

    func testGlobalRateLimitSubjectModeSupportsAliases() {
        setenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE", "actor_forwarded", 1)
        XCTAssertEqual(AppConfig.RateLimit.subjectMode, .actorThenForwarded)

        setenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE", "actor_remote", 1)
        XCTAssertEqual(AppConfig.RateLimit.subjectMode, .actorThenRemoteOnly)

        setenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE", "remote_only", 1)
        XCTAssertEqual(AppConfig.RateLimit.subjectMode, .remoteOnly)
    }

    func testGlobalRateLimitSubjectModeFallsBackForUnknownValue() {
        setenv("GLOBAL_RATE_LIMIT_SUBJECT_MODE", "surprise", 1)
        XCTAssertEqual(AppConfig.RateLimit.subjectMode, .actorThenForwarded)
    }

    func testGlobalRateLimitForwardedHeaderTrustDefaultsToTrue() {
        unsetenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR")
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        XCTAssertTrue(AppConfig.RateLimit.trustForwardedForHeader)
    }

    func testGlobalRateLimitForwardedHeaderTrustParsesBooleanValues() {
        setenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "false", 1)
        XCTAssertFalse(AppConfig.RateLimit.trustForwardedForHeader)

        setenv("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)
        XCTAssertTrue(AppConfig.RateLimit.trustForwardedForHeader)
    }


    func testGlobalRateLimitBypassHeaderEmissionDefaultsFalse() {
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        XCTAssertFalse(AppConfig.RateLimit.emitBypassHeaders)
    }

    func testGlobalRateLimitBypassHeaderEmissionParsesBooleanValues() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "false", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassHeaders)
    }

    func testGlobalRateLimitBypassHeaderEmissionParsesTruthyAliases() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "1", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "yes", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "on", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassHeaders)
    }

    func testGlobalRateLimitBypassHeaderEmissionParsesFalsyAliases() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "0", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "no", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "off", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassHeaders)
    }

    func testGlobalRateLimitBypassHeaderEmissionFallsBackForUnknownValue() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS", "maybe", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassHeaders)
    }

    func testGlobalRateLimitBypassReasonHeaderEmissionDefaultsFalse() {
        unsetenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)
    }

    func testGlobalRateLimitBypassReasonHeaderEmissionParsesBooleanValues() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassReasonHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "false", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)
    }

    func testGlobalRateLimitBypassReasonHeaderEmissionParsesAliases() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "on", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassReasonHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "0", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)
    }

    func testGlobalRateLimitBypassReasonHeaderEmissionParsesTruthyAliases() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "1", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassReasonHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "yes", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassReasonHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "on", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassReasonHeaders)
    }

    func testGlobalRateLimitBypassReasonHeaderEmissionParsesFalsyAliases() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "0", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "no", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "off", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)
    }

    func testGlobalRateLimitBypassReasonHeaderEmissionFallsBackForUnknownValue() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "maybe", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)
    }

    func testGlobalRateLimitBypassReasonHeaderEmissionTrimsWhitespace() {
        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "  true  ", 1)
        XCTAssertTrue(AppConfig.RateLimit.emitBypassReasonHeaders)

        setenv("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "  false  ", 1)
        XCTAssertFalse(AppConfig.RateLimit.emitBypassReasonHeaders)
    }

}
