import Foundation
import XCTest
@testable import MusesServer

final class TokenGeneratorLegacyCompatibilityTests: XCTestCase {
    func testMakeSessionTokenProducesBase64DecodableData() throws {
        for _ in 0..<100 {
            let token = try TokenGenerator.makeSessionToken()
            guard let decoded = Data(base64Encoded: token) else {
                return XCTFail("Expected base64-decodable session token")
            }
            XCTAssertEqual(decoded.count, 32)
        }
    }

    func testMakeSessionTokenIsNotUsingRefreshPrefix() throws {
        for _ in 0..<50 {
            let token = try TokenGenerator.makeSessionToken()
            XCTAssertFalse(token.hasPrefix("rt_v1."))
            XCTAssertNil(TokenGenerator.parseRefreshToken(token))
        }
    }

    func testSessionTokenEntropyAppearsUniqueInSample() throws {
        var seen = Set<String>()

        for _ in 0..<100 {
            let token = try TokenGenerator.makeSessionToken()
            XCTAssertFalse(seen.contains(token), "Unexpected collision in sample")
            seen.insert(token)
        }

        XCTAssertEqual(seen.count, 100)
    }

    func testDefaultExpiryApproximatelyThirtyDaysAhead() {
        let now = Date()
        let expiry = TokenGenerator.defaultExpiry()
        let delta = expiry.timeIntervalSince(now)

        XCTAssertGreaterThanOrEqual(delta, 60 * 60 * 24 * 29.99)
        XCTAssertLessThanOrEqual(delta, 60 * 60 * 24 * 30.01)
    }

    func testLegacySessionTokenDoesNotParseAsRefreshEvenWhenWrapped() throws {
        let session = try TokenGenerator.makeSessionToken()
        let wrapped = "  \(session)  "

        XCTAssertNil(TokenGenerator.parseRefreshToken(session))
        XCTAssertNil(TokenGenerator.parseRefreshToken(wrapped))
    }

    func testIssuedRefreshTokensRemainUnaffectedByLegacyHelpers() throws {
        for _ in 0..<60 {
            let refresh = TokenGenerator.issueRefreshToken()
            let parsed = TokenGenerator.parseRefreshToken(refresh)
            XCTAssertNotNil(parsed)
            XCTAssertEqual(parsed?.raw, refresh)

            let session = try TokenGenerator.makeSessionToken()
            XCTAssertNotEqual(refresh, session)
        }
    }

    func testLegacyTokenLengthDistributionLooksLikeBase64For32Bytes() throws {
        // 32 bytes in padded base64 should usually be 44 chars.
        for _ in 0..<40 {
            let token = try TokenGenerator.makeSessionToken()
            XCTAssertEqual(token.count, 44)
            XCTAssertTrue(token.hasSuffix("="))
        }
    }

    func testRefreshTokenLengthContractRemains49Chars() {
        for _ in 0..<80 {
            let token = TokenGenerator.issueRefreshToken()
            XCTAssertEqual(token.count, 49)
            XCTAssertTrue(token.hasPrefix("rt_v1."))
        }
    }

    func testRefreshAndSessionTokenAlphabetsDifferAsExpected() throws {
        let refresh = TokenGenerator.issueRefreshToken()
        let session = try TokenGenerator.makeSessionToken()

        XCTAssertTrue(refresh.contains("_") || refresh.contains("-") || refresh.contains("."))
        XCTAssertFalse(session.contains("."))
    }

    func testSessionTokenCannotProduceLookupHashBecauseNotRefreshFormat() throws {
        for _ in 0..<50 {
            let session = try TokenGenerator.makeSessionToken()
            XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: session))
        }
    }

    func testLegacySessionTokenTrimmingDoesNotAccidentallyBecomeRefreshFormat() throws {
        let session = try TokenGenerator.makeSessionToken()
        let padded = "\n\t\(session)\r\n"

        XCTAssertNil(TokenGenerator.parseRefreshToken(padded))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: padded))
    }

    func testRefreshParseRejectsSyntheticLegacyLikeBodies() {
        // Base64 with plus/slash/padding is legacy-like and should fail refresh parser.
        let body = String(repeating: "A", count: 42) + "+"
        let token = "rt_v1.\(body)"

        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: token))
    }

    func testManyLegacySessionTokensDoNotConformToRefreshValidator() throws {
        for _ in 0..<120 {
            let session = try TokenGenerator.makeSessionToken()
            XCTAssertNil(TokenGenerator.parseRefreshToken(session))
            XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: session))
        }
    }

    func testRefreshValidationDoesNotAlterLegacyDefaultExpiryBehavior() {
        let first = TokenGenerator.defaultExpiry()
        usleep(10_000)
        let second = TokenGenerator.defaultExpiry()

        XCTAssertGreaterThan(second, first)
        let delta = second.timeIntervalSince(first)
        XCTAssertGreaterThan(delta, 0)
        XCTAssertLessThan(delta, 1)
    }

    func testLegacyAndRefreshGeneratorsCanBeInterleavedSafely() throws {
        for _ in 0..<75 {
            let session = try TokenGenerator.makeSessionToken()
            let refresh = TokenGenerator.issueRefreshToken()

            XCTAssertNil(TokenGenerator.parseRefreshToken(session))
            XCTAssertNotNil(TokenGenerator.parseRefreshToken(refresh))
        }
    }

    func testRefreshHashingStillWorksWhenLegacyTokensArePresent() throws {
        // Simulates mixed traffic where old clients and new clients coexist.
        for _ in 0..<40 {
            _ = try TokenGenerator.makeSessionToken()
            let refresh = TokenGenerator.issueRefreshToken()
            let hash = try TokenGenerator.hashRefreshToken(refresh)
            XCTAssertTrue(try TokenGenerator.verifyRefreshToken(refresh, matches: hash))
        }
    }

    func testLegacyTokenCannotPassRefreshHashing() throws {
        for _ in 0..<20 {
            let session = try TokenGenerator.makeSessionToken()
            XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(session))
        }
    }

    func testLegacyTokenCannotPassRefreshVerifyAgainstAnyHash() throws {
        let refresh = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(refresh)

        for _ in 0..<20 {
            let session = try TokenGenerator.makeSessionToken()
            XCTAssertFalse(try TokenGenerator.verifyRefreshToken(session, matches: hash))
        }
    }

    func testRefreshTokenRoundTripUnaffectedByLegacyAPICalls() throws {
        for _ in 0..<60 {
            _ = try TokenGenerator.makeSessionToken()
            let token = TokenGenerator.issueRefreshToken()
            let parsed = TokenGenerator.parseRefreshToken(token)
            XCTAssertNotNil(parsed)
            XCTAssertEqual(parsed?.raw, token)
        }
    }

    func testLegacySessionTokensRemainPrintableASCIIInSample() throws {
        for _ in 0..<80 {
            let token = try TokenGenerator.makeSessionToken()
            for scalar in token.unicodeScalars {
                XCTAssertTrue(scalar.value >= 43 && scalar.value <= 122)
            }
        }
    }

    func testLegacyAndRefreshOutputsRemainDistinctAcrossLargeSample() throws {
        var legacy = Set<String>()
        var refresh = Set<String>()

        for _ in 0..<120 {
            legacy.insert(try TokenGenerator.makeSessionToken())
            refresh.insert(TokenGenerator.issueRefreshToken())
        }

        XCTAssertEqual(legacy.intersection(refresh).count, 0)
    }

    func testLegacyTokenDoesNotAccidentallyBecomeRefreshAfterSubstringMutation() throws {
        let legacy = try TokenGenerator.makeSessionToken()
        let mutated = "rt_v1." + String(legacy.prefix(43))

        // Prefix injection over legacy bytes should still fail strict refresh parsing.
        XCTAssertNil(TokenGenerator.parseRefreshToken(mutated))
    }
}
