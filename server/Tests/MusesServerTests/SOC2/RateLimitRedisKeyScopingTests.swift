import XCTest
@testable import MusesServer

final class RateLimitRedisKeyScopingTests: XCTestCase {
    func testNormalizedPrefixTrimsWhitespaceAndTrailingSeparators() {
        XCTAssertEqual(
            RateLimitRedisKeyScoping.normalizedPrefix("  prod:auth:limit::|  "),
            "prod:auth:limit"
        )
    }

    func testNormalizedPrefixFallsBackForEmptyInput() {
        XCTAssertEqual(RateLimitRedisKeyScoping.normalizedPrefix(""), "ratelimit")
        XCTAssertEqual(RateLimitRedisKeyScoping.normalizedPrefix("   "), "ratelimit")
        XCTAssertEqual(RateLimitRedisKeyScoping.normalizedPrefix("|||::"), "ratelimit")
    }

    func testScopedKeyUsesNormalizedPrefix() {
        let scoped = RateLimitRedisKeyScoping.scopedKey(
            prefix: " test:prefix:: ",
            rawKey: "ip:1.2.3.4|/auth/login"
        )

        XCTAssertTrue(scoped.hasPrefix("test:prefix|"))
    }

    func testScopedKeyDeterministicForSamePrefixAndRawKey() {
        let first = RateLimitRedisKeyScoping.scopedKey(
            prefix: "tenant:a",
            rawKey: "ip:1.2.3.4|/auth/login"
        )
        let second = RateLimitRedisKeyScoping.scopedKey(
            prefix: "tenant:a",
            rawKey: "ip:1.2.3.4|/auth/login"
        )

        XCTAssertEqual(first, second)
    }

    func testScopedKeyChangesWhenPrefixChanges() {
        let first = RateLimitRedisKeyScoping.scopedKey(
            prefix: "tenant:a",
            rawKey: "ip:1.2.3.4|/auth/login"
        )
        let second = RateLimitRedisKeyScoping.scopedKey(
            prefix: "tenant:b",
            rawKey: "ip:1.2.3.4|/auth/login"
        )

        XCTAssertNotEqual(first, second)
    }

    func testScopedKeyChangesWhenRawKeyChanges() {
        let first = RateLimitRedisKeyScoping.scopedKey(
            prefix: "tenant:a",
            rawKey: "ip:1.2.3.4|/auth/login"
        )
        let second = RateLimitRedisKeyScoping.scopedKey(
            prefix: "tenant:a",
            rawKey: "ip:1.2.3.4|/auth/verify"
        )

        XCTAssertNotEqual(first, second)
    }

    func testScopedKeyEncodesDelimiterCharactersFromRawKey() {
        let raw = "ip:1.2.3.4|/auth/login|pipe:with:chars"
        let scoped = RateLimitRedisKeyScoping.scopedKey(prefix: "tenant:a", rawKey: raw)
        let parts = scoped.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)

        XCTAssertEqual(parts.count, 2)
        XCTAssertEqual(parts[0], "tenant:a")

        let encodedPart = String(parts[1])
        XCTAssertFalse(encodedPart.contains("|"))
        XCTAssertFalse(encodedPart.contains("+"))
        XCTAssertFalse(encodedPart.contains("/"))
        XCTAssertFalse(encodedPart.contains("="))
    }
}
