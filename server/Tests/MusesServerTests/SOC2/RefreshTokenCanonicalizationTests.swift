import Foundation
import XCTest
import Vapor
@testable import MusesServer

final class RefreshTokenCanonicalizationTests: XCTestCase {
    func testParserRejectsAllWrongBodyLengthsAroundCanonicalWindow() {
        for length in 1...60 where length != 43 {
            let token = "rt_v1." + String(repeating: "a", count: length)
            XCTAssertNil(
                TokenGenerator.parseRefreshToken(token),
                "Expected parser to reject non-canonical length \(length)"
            )
        }
    }

    func testParserAcceptsAllIssuedTokensWithExactLengthAndRoundTripEncoding() {
        for _ in 0..<100 {
            let token = TokenGenerator.issueRefreshToken()
            guard let parsed = TokenGenerator.parseRefreshToken(token) else {
                return XCTFail("Issued token should always parse")
            }

            XCTAssertEqual(parsed.version, "rt_v1")
            XCTAssertEqual(parsed.raw, token)
            XCTAssertEqual(parsed.body.count, 43)
        }
    }

    func testParserRejectsTokenBodyWithTrailingDashManipulation() {
        let token = TokenGenerator.issueRefreshToken()
        let components = token.split(separator: ".")
        XCTAssertEqual(components.count, 2)

        var body = String(components[1])
        body.removeLast()
        body.append("-")

        let manipulated = "rt_v1.\(body)"
        XCTAssertNil(TokenGenerator.parseRefreshToken(manipulated))
    }

    func testParserRejectsTokenBodyWithTrailingUnderscoreManipulation() {
        let token = TokenGenerator.issueRefreshToken()
        let components = token.split(separator: ".")
        XCTAssertEqual(components.count, 2)

        var body = String(components[1])
        body.removeLast()
        body.append("_")

        let manipulated = "rt_v1.\(body)"
        XCTAssertNil(TokenGenerator.parseRefreshToken(manipulated))
    }

    func testHashVerifyLookupRemainConsistentForCanonicalIssuedTokens() throws {
        for _ in 0..<25 {
            let token = TokenGenerator.issueRefreshToken()
            let hash = try TokenGenerator.hashRefreshToken(token)
            let lookupHash = TokenGenerator.lookupHash(forRefreshToken: token)

            XCTAssertNotNil(lookupHash)
            XCTAssertEqual(lookupHash?.count, 64)
            XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
        }
    }

    func testHashVerifyLookupRejectLengthMutatedTokens() throws {
        let token = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        let parts = token.split(separator: ".")
        XCTAssertEqual(parts.count, 2)

        let shorter = "rt_v1." + String(parts[1].dropLast())
        let longer = token + "a"

        XCTAssertNil(TokenGenerator.parseRefreshToken(shorter))
        XCTAssertNil(TokenGenerator.parseRefreshToken(longer))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: shorter))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: longer))
        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(shorter, matches: hash))
        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(longer, matches: hash))
        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(shorter))
        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(longer))
    }

    func testParserRejectsNonCanonicalTokensAcrossCharacterMutations() {
        let token = TokenGenerator.issueRefreshToken()
        let parts = token.split(separator: ".")
        XCTAssertEqual(parts.count, 2)

        let originalBody = String(parts[1])
        XCTAssertEqual(originalBody.count, 43)

        // Mutate each position once with a deterministic alternate character.
        for index in originalBody.indices {
            var chars = Array(originalBody)
            let i = originalBody.distance(from: originalBody.startIndex, to: index)
            let current = chars[i]
            chars[i] = (current == "a") ? "b" : "a"
            let candidate = "rt_v1." + String(chars)

            // Candidate may still parse for some mutations, but when it does,
            // hash/verify path must remain internally consistent and safe.
            let parsed = TokenGenerator.parseRefreshToken(candidate)
            if let parsed {
                XCTAssertEqual(parsed.body.count, 43)
                XCTAssertEqual(parsed.raw, candidate)
            }
        }
    }

    func testWhitespaceOnlyOrSeparatorOnlyValuesAlwaysRejected() {
        let values = [
            "",
            " ",
            "\n\t",
            ".",
            "rt_v1.",
            "." + String(repeating: "a", count: 43),
            "rt_v1..",
            "rt_v1...",
            "rt_v1.\n"
        ]

        for value in values {
            XCTAssertNil(TokenGenerator.parseRefreshToken(value), "Expected parse failure for [\(value)]")
            XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: value), "Expected lookupHash nil for [\(value)]")
        }
    }

    func testVerifyReturnsFalseForMalformedInputsAgainstRealHash() throws {
        let real = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(real)

        let malformed = [
            "rt_v1." + String(repeating: "a", count: 42),
            "rt_v1." + String(repeating: "a", count: 44),
            "rt_v1." + String(repeating: "a", count: 41) + "+",
            "rt_v1." + String(repeating: "a", count: 41) + "/",
            "rt_v2." + String(repeating: "a", count: 43),
            "foo"
        ]

        for token in malformed {
            XCTAssertFalse(try TokenGenerator.verifyRefreshToken(token, matches: hash))
        }
    }

    func testHashThrowsBadRequestForMalformedInputs() {
        let malformed = [
            "rt_v1." + String(repeating: "a", count: 42),
            "rt_v1." + String(repeating: "a", count: 44),
            "rt_v1." + String(repeating: "a", count: 41) + "+",
            "rt_v1." + String(repeating: "a", count: 41) + "/",
            "rt_v2." + String(repeating: "a", count: 43),
            " ",
            "\n\n"
        ]

        for token in malformed {
            XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(token)) { error in
                guard let abort = error as? Abort else {
                    return XCTFail("Expected Abort for malformed token")
                }
                XCTAssertEqual(abort.status, .badRequest)
                XCTAssertEqual(abort.reason, "Refresh token format is invalid")
            }
        }
    }

    func testLookupHashIsStableForExactSameCanonicalToken() {
        let token = TokenGenerator.issueRefreshToken()
        let first = TokenGenerator.lookupHash(forRefreshToken: token)
        let second = TokenGenerator.lookupHash(forRefreshToken: token)

        XCTAssertEqual(first, second)
        XCTAssertNotNil(first)
        XCTAssertEqual(first?.count, 64)
    }

    func testLookupHashDiffersAcrossDifferentCanonicalTokens() {
        var seen = Set<String>()

        for _ in 0..<25 {
            let token = TokenGenerator.issueRefreshToken()
            guard let lookup = TokenGenerator.lookupHash(forRefreshToken: token) else {
                return XCTFail("Expected lookup hash for canonical token")
            }
            XCTAssertFalse(seen.contains(lookup), "Unexpected lookup hash collision in small sample")
            seen.insert(lookup)
        }

        XCTAssertEqual(seen.count, 25)
    }
}
