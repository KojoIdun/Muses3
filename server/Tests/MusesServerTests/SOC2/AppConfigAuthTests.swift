import XCTest
@testable import MusesServer

final class AppConfigAuthTests: XCTestCase {
    override func tearDown() {
        unsetenv("MAX_CONCURRENT_SESSIONS")
        unsetenv("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS")
        unsetenv("AUTH_CLOCK_SKEW_SECONDS")
        unsetenv("ENABLE_INTERNAL_ACTOR_HEADERS")
        unsetenv("INTERNAL_ACTOR_SHARED_SECRET")
        unsetenv("JWT_ISSUER")
        unsetenv("JWT_AUDIENCE")
        unsetenv("JWT_ACCESS_TTL_SECONDS")
        unsetenv("JWT_SIGNING_SECRET")
        unsetenv("JWT_ACTIVE_KID")
        unsetenv("JWT_PREVIOUS_SIGNING_SECRETS")
        unsetenv("JWT_BEARER_FAILURE_MODE")
        unsetenv("JWT_FAILURE_TELEMETRY_LEVEL")
        unsetenv("JWT_STARTUP_VALIDATION_MODE")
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

    func testMaxConcurrentSessionsUsesDefaultWhenUnset() {
        unsetenv("MAX_CONCURRENT_SESSIONS")
        XCTAssertEqual(AppConfig.Auth.maxConcurrentSessions, 5)
    }

    func testMaxConcurrentSessionsClampsToMinimumOne() {
        setenv("MAX_CONCURRENT_SESSIONS", "0", 1)
        XCTAssertEqual(AppConfig.Auth.maxConcurrentSessions, 1)
    }

    func testMaxConcurrentSessionsUsesConfiguredValue() {
        setenv("MAX_CONCURRENT_SESSIONS", "12", 1)
        XCTAssertEqual(AppConfig.Auth.maxConcurrentSessions, 12)
    }

    func testRefreshFamilyMaxAgeUsesDefaultAndMinimumClamp() {
        unsetenv("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS")
        XCTAssertEqual(AppConfig.Auth.refreshFamilyMaxAgeSeconds, 60 * 60 * 24 * 30)

        setenv("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS", "1", 1)
        XCTAssertEqual(AppConfig.Auth.refreshFamilyMaxAgeSeconds, 60)
    }

    func testRefreshFamilyMaxAgeUsesConfiguredValue() {
        setenv("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS", "3600", 1)
        XCTAssertEqual(AppConfig.Auth.refreshFamilyMaxAgeSeconds, 3600)
    }

    func testClockSkewUsesDefaultAndMinimumClamp() {
        unsetenv("AUTH_CLOCK_SKEW_SECONDS")
        XCTAssertEqual(AppConfig.Auth.clockSkewSeconds, 120)

        setenv("AUTH_CLOCK_SKEW_SECONDS", "-5", 1)
        XCTAssertEqual(AppConfig.Auth.clockSkewSeconds, 0)
    }

    func testClockSkewUsesConfiguredValue() {
        setenv("AUTH_CLOCK_SKEW_SECONDS", "30", 1)
        XCTAssertEqual(AppConfig.Auth.clockSkewSeconds, 30)
    }

    func testInternalActorHeadersEnabledDefaultsFalse() {
        unsetenv("ENABLE_INTERNAL_ACTOR_HEADERS")
        XCTAssertFalse(AppConfig.Auth.internalActorHeadersEnabled)
    }

    func testInternalActorHeadersEnabledParsesOnValue() {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "on", 1)
        XCTAssertTrue(AppConfig.Auth.internalActorHeadersEnabled)
    }

    func testInternalActorHeadersEnabledTreatsUnknownValueAsDefaultFalse() {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "definitely", 1)
        XCTAssertFalse(AppConfig.Auth.internalActorHeadersEnabled)
    }

    func testInternalActorSharedSecretTrimsAndRejectsEmpty() {
        setenv("INTERNAL_ACTOR_SHARED_SECRET", "   ", 1)
        XCTAssertNil(AppConfig.Auth.internalActorSharedSecret)

        setenv("INTERNAL_ACTOR_SHARED_SECRET", "  test-secret  ", 1)
        XCTAssertEqual(AppConfig.Auth.internalActorSharedSecret, "test-secret")
    }

    func testNumericConfigUsesFallbackWhenValueIsInvalid() {
        setenv("MAX_CONCURRENT_SESSIONS", "abc", 1)
        XCTAssertEqual(AppConfig.Auth.maxConcurrentSessions, 5)

        setenv("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS", "abc", 1)
        XCTAssertEqual(AppConfig.Auth.refreshFamilyMaxAgeSeconds, 60 * 60 * 24 * 30)

        setenv("AUTH_CLOCK_SKEW_SECONDS", "abc", 1)
        XCTAssertEqual(AppConfig.Auth.clockSkewSeconds, 120)
    }

    func testJWTDefaultsWhenUnset() {
        unsetenv("JWT_ISSUER")
        unsetenv("JWT_AUDIENCE")
        unsetenv("JWT_ACCESS_TTL_SECONDS")
        unsetenv("JWT_SIGNING_SECRET")
        unsetenv("JWT_ACTIVE_KID")
        unsetenv("JWT_PREVIOUS_SIGNING_SECRETS")

        XCTAssertEqual(AppConfig.Auth.JWT.issuer, "muses-server")
        XCTAssertEqual(AppConfig.Auth.JWT.audience, "muses-ios")
        XCTAssertEqual(AppConfig.Auth.JWT.accessTokenTTLSeconds, 900)
        XCTAssertEqual(AppConfig.Auth.JWT.activeSigningSecret, "dev-signing-secret-change-me")
        XCTAssertEqual(AppConfig.Auth.JWT.activeKeyID, "default")
        XCTAssertTrue(AppConfig.Auth.JWT.previousSecretsByKeyID.isEmpty)
    }

    func testJWTValuesTrimAndClamp() {
        setenv("JWT_ISSUER", "  issuer-prod ", 1)
        setenv("JWT_AUDIENCE", " ios-prod  ", 1)
        setenv("JWT_ACCESS_TTL_SECONDS", "30", 1)
        setenv("JWT_SIGNING_SECRET", " secure-secret ", 1)
        setenv("JWT_ACTIVE_KID", " kid-v2 ", 1)

        XCTAssertEqual(AppConfig.Auth.JWT.issuer, "issuer-prod")
        XCTAssertEqual(AppConfig.Auth.JWT.audience, "ios-prod")
        XCTAssertEqual(AppConfig.Auth.JWT.accessTokenTTLSeconds, 60)
        XCTAssertEqual(AppConfig.Auth.JWT.activeSigningSecret, "secure-secret")
        XCTAssertEqual(AppConfig.Auth.JWT.activeKeyID, "kid-v2")
    }

    func testJWTInvalidTTLUsesFallback() {
        setenv("JWT_ACCESS_TTL_SECONDS", "not-an-int", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.accessTokenTTLSeconds, 900)
    }

    func testJWTPreviousSecretsParsingSupportsMultiplePairs() {
        setenv(
            "JWT_PREVIOUS_SIGNING_SECRETS",
            "kid-v1:secret-one,kid-v0:secret-two",
            1
        )

        let map = AppConfig.Auth.JWT.previousSecretsByKeyID
        XCTAssertEqual(map["kid-v1"], "secret-one")
        XCTAssertEqual(map["kid-v0"], "secret-two")
        XCTAssertEqual(map.count, 2)
    }

    func testJWTPreviousSecretsParsingIgnoresInvalidAndDuplicateEntries() {
        setenv(
            "JWT_PREVIOUS_SIGNING_SECRETS",
            "kid-a:secret-a,missing-colon, :secret-b,kid-a:duplicate,kid-b:secret-b,",
            1
        )

        let map = AppConfig.Auth.JWT.previousSecretsByKeyID
        XCTAssertEqual(map["kid-a"], "secret-a")
        XCTAssertEqual(map["kid-b"], "secret-b")
        XCTAssertNil(map["missing-colon"])
        XCTAssertEqual(map.count, 2)
    }

    func testJWTBearerFailureModeDefaultsToPassthrough() {
        unsetenv("JWT_BEARER_FAILURE_MODE")
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .passthrough)
    }

    func testJWTBearerFailureModeAcceptsPassthroughLiteral() {
        setenv("JWT_BEARER_FAILURE_MODE", "passthrough", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .passthrough)
    }

    func testJWTBearerFailureModeAcceptsUnauthorizedLiteral() {
        setenv("JWT_BEARER_FAILURE_MODE", "unauthorized", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .unauthorized)
    }

    func testJWTBearerFailureModeAcceptsRejectAlias() {
        setenv("JWT_BEARER_FAILURE_MODE", "reject", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .unauthorized)
    }

    func testJWTBearerFailureModeTrimsAndLowercasesInput() {
        setenv("JWT_BEARER_FAILURE_MODE", "  UnAuthOrized  ", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .unauthorized)
    }

    func testJWTBearerFailureModeFallsBackForUnknownValues() {
        setenv("JWT_BEARER_FAILURE_MODE", "whatever", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .passthrough)
    }

    func testJWTBearerFailureModeAcceptsInvalidTokenOnlyAlias() {
        setenv("JWT_BEARER_FAILURE_MODE", "invalid_token_only", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .unauthorizedTokenOnly)
    }

    func testJWTBearerFailureModeAcceptsTokenOnlyAlias() {
        setenv("JWT_BEARER_FAILURE_MODE", "token_only", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .unauthorizedTokenOnly)
    }

    func testJWTBearerFailureModeAcceptsEnumLiteral() {
        setenv("JWT_BEARER_FAILURE_MODE", "unauthorizedTokenOnly", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.bearerValidationFailureMode, .unauthorizedTokenOnly)
    }

    func testJWTFailureTelemetryLevelDefaultsToKindAndCode() {
        unsetenv("JWT_FAILURE_TELEMETRY_LEVEL")
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .kindAndCode)
    }

    func testJWTFailureTelemetryLevelSupportsNoneAndAlias() {
        setenv("JWT_FAILURE_TELEMETRY_LEVEL", "none", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .none)

        setenv("JWT_FAILURE_TELEMETRY_LEVEL", "off", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .none)
    }

    func testJWTFailureTelemetryLevelSupportsKind() {
        setenv("JWT_FAILURE_TELEMETRY_LEVEL", "kind", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .kind)
    }

    func testJWTFailureTelemetryLevelSupportsKindAndCodeAliases() {
        setenv("JWT_FAILURE_TELEMETRY_LEVEL", "kindAndCode", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .kindAndCode)

        setenv("JWT_FAILURE_TELEMETRY_LEVEL", "full", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .kindAndCode)

        setenv("JWT_FAILURE_TELEMETRY_LEVEL", "detailed", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .kindAndCode)
    }

    func testJWTFailureTelemetryLevelFallsBackForUnknownValue() {
        setenv("JWT_FAILURE_TELEMETRY_LEVEL", "nope", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.failureTelemetryLevel, .kindAndCode)
    }

    func testJWTStartupValidationModeDefaultsToWarn() {
        unsetenv("JWT_STARTUP_VALIDATION_MODE")
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .warn)
    }

    func testJWTStartupValidationModeSupportsOffAndAlias() {
        setenv("JWT_STARTUP_VALIDATION_MODE", "off", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .off)

        setenv("JWT_STARTUP_VALIDATION_MODE", "disabled", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .off)
    }

    func testJWTStartupValidationModeSupportsWarnAndAlias() {
        setenv("JWT_STARTUP_VALIDATION_MODE", "warn", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .warn)

        setenv("JWT_STARTUP_VALIDATION_MODE", "log", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .warn)
    }

    func testJWTStartupValidationModeSupportsFailAliases() {
        setenv("JWT_STARTUP_VALIDATION_MODE", "fail", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .fail)

        setenv("JWT_STARTUP_VALIDATION_MODE", "strict", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .fail)

        setenv("JWT_STARTUP_VALIDATION_MODE", "enforce", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .fail)
    }

    func testJWTStartupValidationModeFallsBackForUnknownValue() {
        setenv("JWT_STARTUP_VALIDATION_MODE", "maybe", 1)
        XCTAssertEqual(AppConfig.Auth.JWT.startupValidationMode, .warn)
    }

    func testAuthRateLimitDefaultsWhenUnset() {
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

        XCTAssertFalse(AppConfig.Auth.RateLimit.enabled)
        XCTAssertEqual(AppConfig.Auth.RateLimit.maxRequests, 10)
        XCTAssertEqual(AppConfig.Auth.RateLimit.windowSeconds, 60)
        XCTAssertNil(AppConfig.Auth.RateLimit.policiesRaw)
        XCTAssertEqual(AppConfig.Auth.RateLimit.backend, "in_memory")
        XCTAssertNil(AppConfig.Auth.RateLimit.redisURL)
        XCTAssertEqual(AppConfig.Auth.RateLimit.redisKeyPrefix, "muses:auth:ratelimit")
    }

    func testAuthRateLimitEnabledParsesBooleanValues() {
        setenv("AUTH_RATE_LIMIT_ENABLED", "true", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.enabled)

        setenv("AUTH_RATE_LIMIT_ENABLED", "1", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.enabled)

        setenv("AUTH_RATE_LIMIT_ENABLED", "off", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.enabled)
    }

    func testAuthRateLimitNumericConfigClampsToMinimums() {
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "0", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "0", 1)

        XCTAssertEqual(AppConfig.Auth.RateLimit.maxRequests, 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.windowSeconds, 1)
    }

    func testAuthRateLimitNumericConfigUsesFallbackForInvalidValues() {
        setenv("AUTH_RATE_LIMIT_MAX_REQUESTS", "abc", 1)
        setenv("AUTH_RATE_LIMIT_WINDOW_SECONDS", "def", 1)

        XCTAssertEqual(AppConfig.Auth.RateLimit.maxRequests, 10)
        XCTAssertEqual(AppConfig.Auth.RateLimit.windowSeconds, 60)
    }

    func testAuthRateLimitPoliciesAndBackendTrimValues() {
        setenv("AUTH_RATE_LIMIT_POLICIES", "  /auth/login=2/60  ", 1)
        setenv("AUTH_RATE_LIMIT_BACKEND", "  redis  ", 1)
        setenv("AUTH_RATE_LIMIT_REDIS_URL", "  redis://localhost:6379/0  ", 1)
        setenv("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX", "  prod:auth:rate  ", 1)

        XCTAssertEqual(AppConfig.Auth.RateLimit.policiesRaw, "/auth/login=2/60")
        XCTAssertEqual(AppConfig.Auth.RateLimit.backend, "redis")
        XCTAssertEqual(AppConfig.Auth.RateLimit.redisURL, "redis://localhost:6379/0")
        XCTAssertEqual(AppConfig.Auth.RateLimit.redisKeyPrefix, "prod:auth:rate")
    }

    func testAuthRateLimitRedisKeyPrefixDefaultsWhenBlank() {
        setenv("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX", "   ", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.redisKeyPrefix, "muses:auth:ratelimit")
    }


    func testAuthRateLimitProfileDefaultsToConservative() {
        unsetenv("AUTH_RATE_LIMIT_PROFILE")
        XCTAssertEqual(AppConfig.Auth.RateLimit.profile, .conservative)
    }

    func testAuthRateLimitProfileSupportsStrictAndCustom() {
        setenv("AUTH_RATE_LIMIT_PROFILE", "strict", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.profile, .strict)

        setenv("AUTH_RATE_LIMIT_PROFILE", "custom", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.profile, .custom)
    }

    func testAuthRateLimitProfileFallsBackForUnknownValue() {
        setenv("AUTH_RATE_LIMIT_PROFILE", "nope", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.profile, .conservative)
    }

    func testAuthRateLimitEffectivePoliciesUsesConservativeProfileByDefault() {
        unsetenv("AUTH_RATE_LIMIT_POLICIES")
        unsetenv("AUTH_RATE_LIMIT_EXEMPT_PATHS")
        unsetenv("AUTH_RATE_LIMIT_PROFILE")

        XCTAssertEqual(
            AppConfig.Auth.RateLimit.effectivePoliciesRaw,
            "/auth/login=8/60,/auth/verify=8/60,/auth/resend=4/300,/auth/signup/start=4/300,/auth/signup/resend=4/300"
        )
    }

    func testAuthRateLimitEffectivePoliciesUsesStrictProfileWhenConfigured() {
        unsetenv("AUTH_RATE_LIMIT_POLICIES")
        unsetenv("AUTH_RATE_LIMIT_EXEMPT_PATHS")
        setenv("AUTH_RATE_LIMIT_PROFILE", "strict", 1)

        XCTAssertEqual(
            AppConfig.Auth.RateLimit.effectivePoliciesRaw,
            "/auth/login=4/60,/auth/verify=4/60,/auth/resend=2/300,/auth/signup/start=2/300,/auth/signup/verify=3/300,/auth/signup/resend=2/300,/auth/signup/username/check=8/300"
        )
    }

    func testAuthRateLimitEffectivePoliciesUsesExplicitConfigOverProfile() {
        setenv("AUTH_RATE_LIMIT_PROFILE", "strict", 1)
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/login=2/60", 1)

        XCTAssertEqual(AppConfig.Auth.RateLimit.effectivePoliciesRaw, "/auth/login=2/60")
    }

    func testAuthRateLimitEffectivePoliciesIsNilForCustomProfileWithoutConfig() {
        unsetenv("AUTH_RATE_LIMIT_POLICIES")
        unsetenv("AUTH_RATE_LIMIT_EXEMPT_PATHS")
        setenv("AUTH_RATE_LIMIT_PROFILE", "custom", 1)

        XCTAssertNil(AppConfig.Auth.RateLimit.effectivePoliciesRaw)
    }


    func testAuthRateLimitSubjectModeDefaultsToRemoteOnly() {
        unsetenv("AUTH_RATE_LIMIT_SUBJECT_MODE")
        XCTAssertEqual(AppConfig.Auth.RateLimit.subjectMode, .remoteOnly)
    }

    func testAuthRateLimitSubjectModeSupportsForwardedAliases() {
        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "forwarded", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.subjectMode, .forwardedOrRemote)

        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "xff", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.subjectMode, .forwardedOrRemote)

        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "remote_only", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.subjectMode, .remoteOnly)
    }

    func testAuthRateLimitSubjectModeFallsBackForUnknownValues() {
        setenv("AUTH_RATE_LIMIT_SUBJECT_MODE", "nope", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.subjectMode, .remoteOnly)
    }

    func testAuthRateLimitKeyModeDefaultsToPathOnly() {
        unsetenv("AUTH_RATE_LIMIT_KEY_MODE")
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .pathOnly)
    }

    func testAuthRateLimitKeyModeSupportsMethodAndPathAliases() {
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "methodAndPath", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .methodAndPath)

        setenv("AUTH_RATE_LIMIT_KEY_MODE", "method_path", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .methodAndPath)

        setenv("AUTH_RATE_LIMIT_KEY_MODE", "methodandpath", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .methodAndPath)
    }

    func testAuthRateLimitKeyModeSupportsPathAliases() {
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "path", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .pathOnly)

        setenv("AUTH_RATE_LIMIT_KEY_MODE", "path_only", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .pathOnly)
    }

    func testAuthRateLimitKeyModeSupportsSubjectOnlyAliases() {
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subjectOnly", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .subjectOnly)

        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subject", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .subjectOnly)

        setenv("AUTH_RATE_LIMIT_KEY_MODE", "subject_only", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .subjectOnly)
    }

    func testAuthRateLimitKeyModeFallsBackForUnknownValue() {
        setenv("AUTH_RATE_LIMIT_KEY_MODE", "separateBucketsMaybe", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.keyMode, .pathOnly)
    }

    func testAuthRateLimitForwardedTrustDefaultsFalse() {
        unsetenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR")
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        XCTAssertFalse(AppConfig.Auth.RateLimit.trustForwardedForHeader)
    }

    func testAuthRateLimitForwardedTrustParsesBooleanValues() {
        setenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "true", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.trustForwardedForHeader)

        setenv("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR", "false", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.trustForwardedForHeader)
    }


    func testAuthRateLimitExemptPathsDefaultsToEmpty() {
        unsetenv("AUTH_RATE_LIMIT_EXEMPT_PATHS")
        XCTAssertTrue(AppConfig.Auth.RateLimit.exemptPaths.isEmpty)
    }

    func testAuthRateLimitExemptPathsNormalizeAndDeduplicateEntries() {
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "auth/public, /auth/public/, /auth/public/*, /auth/public/*", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.exemptPaths, ["/auth/public", "/auth/public*"])
    }

    func testAuthRateLimitExemptPathsSkipsInvalidWildcardOnlyEntry() {
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "*,/auth/health", 1)
        XCTAssertEqual(AppConfig.Auth.RateLimit.exemptPaths, ["/auth/health"])
    }


    func testAuthRateLimitBypassHeaderEmissionDefaultsFalse() {
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassHeaders)
    }

    func testAuthRateLimitBypassHeaderEmissionParsesBooleanValues() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "true", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "false", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassHeaders)
    }


    func testAuthRateLimitBypassHeaderEmissionFallsBackForUnknownValue() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "sometimes", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassHeaders)
    }


    func testAuthRateLimitBypassHeaderEmissionAcceptsOnAlias() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "on", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassHeaders)
    }

    func testAuthRateLimitBypassReasonHeaderEmissionDefaultsFalse() {
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)
    }

    func testAuthRateLimitBypassReasonHeaderEmissionParsesBooleanValues() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "false", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)
    }

    func testAuthRateLimitBypassReasonHeaderEmissionParsesAliases() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "yes", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "off", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)
    }

    func testAuthRateLimitBypassReasonHeaderEmissionParsesTruthyAliases() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "1", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "on", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "yes", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)
    }

    func testAuthRateLimitBypassReasonHeaderEmissionParsesFalsyAliases() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "0", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "off", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "no", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)
    }

    func testAuthRateLimitBypassReasonHeaderEmissionFallsBackForUnknownValue() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "sometimes", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)
    }

    func testAuthRateLimitBypassReasonHeaderEmissionTrimsWhitespace() {
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "  true  ", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "  false  ", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitBypassReasonHeaders)
    }

    func testAuthRateLimitPolicyHeaderEmissionDefaultsFalse() {
        unsetenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS")
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitPolicyHeaders)
    }

    func testAuthRateLimitPolicyHeaderEmissionParsesBooleanValues() {
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitPolicyHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "false", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitPolicyHeaders)
    }

    func testAuthRateLimitPolicyHeaderEmissionParsesAliases() {
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "1", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitPolicyHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "yes", 1)
        XCTAssertTrue(AppConfig.Auth.RateLimit.emitPolicyHeaders)

        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "off", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitPolicyHeaders)
    }

    func testAuthRateLimitPolicyHeaderEmissionFallsBackForUnknownValue() {
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "sometimes", 1)
        XCTAssertFalse(AppConfig.Auth.RateLimit.emitPolicyHeaders)
    }

}
