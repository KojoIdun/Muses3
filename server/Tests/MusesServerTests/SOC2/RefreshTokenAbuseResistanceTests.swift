import Foundation
import XCTest
import Vapor
@testable import MusesServer

final class RefreshTokenAbuseResistanceTests: XCTestCase {
    func testParserRejectsVeryLargeBodiesFastByLengthGuard() {
        let hugeBody = String(repeating: "a", count: 50_000)
        let token = "rt_v1.\(hugeBody)"

        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: token))
    }

    func testParserRejectsOversizedRawStringEvenIfPrefixLooksValid() {
        let token = "rt_v1." + String(repeating: "a", count: 122)
        XCTAssertGreaterThan(token.utf8.count, 128)

        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsTokenAtAndAboveRawLengthLimitWithPaddingNoise() {
        let canonical = TokenGenerator.issueRefreshToken()
        XCTAssertEqual(canonical.utf8.count, 49)

        let atLimit = canonical + String(repeating: "x", count: 79)
        XCTAssertEqual(atLimit.utf8.count, 128)
        XCTAssertNil(TokenGenerator.parseRefreshToken(atLimit))

        let aboveLimit = canonical + String(repeating: "x", count: 80)
        XCTAssertEqual(aboveLimit.utf8.count, 129)
        XCTAssertNil(TokenGenerator.parseRefreshToken(aboveLimit))
    }

    func testHashRejectsHugeInputWithBadRequest() {
        let hugeBody = String(repeating: "a", count: 100_000)
        let token = "rt_v1.\(hugeBody)"

        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(token)) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort for huge malformed token")
            }
            XCTAssertEqual(abort.status, .badRequest)
            XCTAssertEqual(abort.reason, "Refresh token format is invalid")
        }
    }

    func testVerifyReturnsFalseForHugeInput() throws {
        let valid = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(valid)

        let hugeBody = String(repeating: "a", count: 100_000)
        let hugeToken = "rt_v1.\(hugeBody)"

        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(hugeToken, matches: hash))
    }

    func testParserRejectsUnicodeConfusableSeparator() {
        // U+FF0E fullwidth dot should not act as separator.
        let fullwidthDot = "．"
        let token = "rt_v1\(fullwidthDot)" + String(repeating: "a", count: 43)

        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsUnicodeConfusableBodyCharacters() {
        // U+FF3F fullwidth underscore
        let body = String(repeating: "a", count: 42) + "＿"
        let token = "rt_v1.\(body)"

        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsTabAndCarriageReturnInsideBody() {
        let withTab = "rt_v1." + String(repeating: "a", count: 42) + "\t"
        let withCR = "rt_v1." + String(repeating: "a", count: 42) + "\r"

        XCTAssertNil(TokenGenerator.parseRefreshToken(withTab))
        XCTAssertNil(TokenGenerator.parseRefreshToken(withCR))
    }

    func testParserAcceptsLeadingTrailingWhitespaceOnlyForCanonicalToken() {
        let token = TokenGenerator.issueRefreshToken()
        let wrapped = "\n\t  \(token)  \r\n"
        let parsed = TokenGenerator.parseRefreshToken(wrapped)

        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.raw, token)
    }

    func testLookupHashRejectsMalformedCorpus() {
        let malformed = [
            "",
            " ",
            "rt_v1.",
            "rt_v1..",
            "rt_v1." + String(repeating: "a", count: 42),
            "rt_v1." + String(repeating: "a", count: 44),
            "rt_v2." + String(repeating: "a", count: 43),
            "rt_v1." + String(repeating: "a", count: 41) + "+",
            "rt_v1." + String(repeating: "a", count: 41) + "/",
            "rt_v1." + String(repeating: "a", count: 42) + "="
        ]

        for value in malformed {
            XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: value), "Expected nil lookup hash for [\(value)]")
        }
    }

    func testHashAndVerifyStayConsistentAcrossManyIssuedTokens() throws {
        for _ in 0..<75 {
            let token = TokenGenerator.issueRefreshToken()
            let hash = try TokenGenerator.hashRefreshToken(token)
            let verify = try TokenGenerator.verifyRefreshToken(token, matches: hash)

            XCTAssertTrue(verify)
            XCTAssertNotNil(TokenGenerator.lookupHash(forRefreshToken: token))
        }
    }

    func testHashRejectsMalformedCorpusWithBadRequest() {
        let malformed = [
            "rt_v1." + String(repeating: "a", count: 42),
            "rt_v1." + String(repeating: "a", count: 44),
            "rt_v1." + String(repeating: "a", count: 41) + "+",
            "rt_v1." + String(repeating: "a", count: 41) + "/",
            "rt_v1." + String(repeating: "a", count: 42) + "=",
            "rt_v2." + String(repeating: "a", count: 43),
            "rt_v1." + String(repeating: "a", count: 200)
        ]

        for value in malformed {
            XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(value)) { error in
                guard let abort = error as? Abort else {
                    return XCTFail("Expected Abort for malformed value")
                }
                XCTAssertEqual(abort.status, .badRequest)
                XCTAssertEqual(abort.reason, "Refresh token format is invalid")
            }
        }
    }

    func testVerifyReturnsFalseForMalformedCorpusAgainstValidHash() throws {
        let token = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        let malformed = [
            "rt_v1." + String(repeating: "a", count: 42),
            "rt_v1." + String(repeating: "a", count: 44),
            "rt_v1." + String(repeating: "a", count: 41) + "+",
            "rt_v1." + String(repeating: "a", count: 41) + "/",
            "rt_v1." + String(repeating: "a", count: 42) + "=",
            "rt_v2." + String(repeating: "a", count: 43),
            "rt_v1." + String(repeating: "a", count: 200),
            "foo",
            "."
        ]

        for value in malformed {
            XCTAssertFalse(try TokenGenerator.verifyRefreshToken(value, matches: hash))
        }
    }

    func testDifferentValidTokensProduceDifferentLookupHashesInSample() {
        var hashes = Set<String>()
        for _ in 0..<60 {
            let token = TokenGenerator.issueRefreshToken()
            guard let hash = TokenGenerator.lookupHash(forRefreshToken: token) else {
                return XCTFail("Expected lookup hash for canonical token")
            }
            XCTAssertFalse(hashes.contains(hash))
            hashes.insert(hash)
        }

        XCTAssertEqual(hashes.count, 60)
    }

    func testParserRejectsRepeatedDotInjectionAttempts() {
        for count in 2...12 {
            let body = String(repeating: "a", count: 43)
            let token = "rt_v1" + String(repeating: ".", count: count) + body
            XCTAssertNil(TokenGenerator.parseRefreshToken(token))
        }
    }

    func testParserOnlyAcceptsExpectedPrefixCasing() {
        let body = String(repeating: "a", count: 43)
        let variants = [
            "RT_V1.\(body)",
            "Rt_v1.\(body)",
            "rt_V1.\(body)",
            "rt_v1 .\(body)"
        ]

        for variant in variants {
            XCTAssertNil(TokenGenerator.parseRefreshToken(variant))
        }
    }

    func testParserAcceptsLeadingWhitespaceByDesignNormalization() {
        let token = TokenGenerator.issueRefreshToken()
        let padded = " \(token)"
        let parsed = TokenGenerator.parseRefreshToken(padded)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.raw, token)
    }
}
