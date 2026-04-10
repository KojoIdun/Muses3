import XCTest
@testable import MusesServer

final class AppConfigAuthTests: XCTestCase {
    override func tearDown() {
        unsetenv("MAX_CONCURRENT_SESSIONS")
        unsetenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH")
        unsetenv("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS")
        unsetenv("AUTH_CLOCK_SKEW_SECONDS")
        unsetenv("ENABLE_INTERNAL_ACTOR_HEADERS")
        unsetenv("INTERNAL_ACTOR_SHARED_SECRET")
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

    func testDisableLegacySessionRefreshDefaultsFalse() {
        unsetenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH")
        XCTAssertFalse(AppConfig.Auth.disableLegacySessionRefresh)
    }

    func testDisableLegacySessionRefreshParsesTrueVariants() {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "true", 1)
        XCTAssertTrue(AppConfig.Auth.disableLegacySessionRefresh)

        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "1", 1)
        XCTAssertTrue(AppConfig.Auth.disableLegacySessionRefresh)

        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "yes", 1)
        XCTAssertTrue(AppConfig.Auth.disableLegacySessionRefresh)
    }

    func testDisableLegacySessionRefreshParsesFalseVariants() {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "false", 1)
        XCTAssertFalse(AppConfig.Auth.disableLegacySessionRefresh)

        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "0", 1)
        XCTAssertFalse(AppConfig.Auth.disableLegacySessionRefresh)

        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "no", 1)
        XCTAssertFalse(AppConfig.Auth.disableLegacySessionRefresh)
    }

    func testDisableLegacySessionRefreshUnknownValueFallsBackToDefaultFalse() {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "maybe", 1)
        XCTAssertFalse(AppConfig.Auth.disableLegacySessionRefresh)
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
}
