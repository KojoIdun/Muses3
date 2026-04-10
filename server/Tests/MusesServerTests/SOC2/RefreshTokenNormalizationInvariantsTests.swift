import Foundation
import XCTest
import Vapor
@testable import MusesServer

final class RefreshTokenNormalizationInvariantsTests: XCTestCase {
    func testParseHashVerifyLookupUseSameOuterWhitespaceNormalization() throws {
        let token = TokenGenerator.issueRefreshToken()
        let padded = "\n\t  \(token)  \r\n"

        let parsed = TokenGenerator.parseRefreshToken(padded)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.raw, token)

        let hash = try TokenGenerator.hashRefreshToken(padded)
        XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
        XCTAssertTrue(try TokenGenerator.verifyRefreshToken(padded, matches: hash))

        let lookupFromRaw = TokenGenerator.lookupHash(forRefreshToken: token)
        let lookupFromPadded = TokenGenerator.lookupHash(forRefreshToken: padded)
        XCTAssertEqual(lookupFromRaw, lookupFromPadded)
    }

    func testHashRequiredErrorRemainsForOnlyWhitespaceInputs() {
        let values = ["", " ", "\n", "\t", "\r\n", " \n\t "]

        for value in values {
            XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(value)) { error in
                guard let abort = error as? Abort else {
                    return XCTFail("Expected Abort for blank token")
                }
                XCTAssertEqual(abort.status, .badRequest)
                XCTAssertEqual(abort.reason, "Refresh token is required")
            }
        }
    }

    func testVerifyReturnsFalseForOnlyWhitespaceInputs() throws {
        let valid = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(valid)

        let values = ["", " ", "\n", "\t", "\r\n", " \n\t "]
        for value in values {
            XCTAssertFalse(try TokenGenerator.verifyRefreshToken(value, matches: hash))
        }
    }

    func testLookupHashRejectsOnlyWhitespaceInputs() {
        let values = ["", " ", "\n", "\t", "\r\n", " \n\t "]

        for value in values {
            XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: value))
        }
    }

    func testHashRejectsTokensWithValidOuterWhitespaceButInvalidInnerWhitespace() {
        let token = TokenGenerator.issueRefreshToken()
        let parts = token.split(separator: ".")
        XCTAssertEqual(parts.count, 2)

        let malformed = [
            "rt_v1. \(parts[1])",
            "rt_v1.\(parts[1]) ",
            "rt_v1.\t\(parts[1])",
            "rt_v1.\(parts[1])\t",
            "rt_v1.\n\(parts[1])",
            "rt_v1.\(parts[1])\n"
        ]

        for value in malformed {
            XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(value)) { error in
                guard let abort = error as? Abort else {
                    return XCTFail("Expected Abort for malformed inner whitespace token")
                }
                XCTAssertEqual(abort.status, .badRequest)
                XCTAssertEqual(abort.reason, "Refresh token format is invalid")
            }
        }
    }

    func testParseAndLookupAreStableAcrossPaddedValidCorpus() {
        var seen = Set<String>()

        for _ in 0..<50 {
            let token = TokenGenerator.issueRefreshToken()
            let variants = [
                token,
                " \(token)",
                "\n\(token)",
                "\t\(token)",
                "\(token) ",
                "\(token)\n",
                "\(token)\t",
                "\n\t\(token)\r\n"
            ]

            let canonicalLookup = TokenGenerator.lookupHash(forRefreshToken: token)
            XCTAssertNotNil(canonicalLookup)

            for variant in variants {
                let parsed = TokenGenerator.parseRefreshToken(variant)
                XCTAssertNotNil(parsed)
                XCTAssertEqual(parsed?.raw, token)

                let lookup = TokenGenerator.lookupHash(forRefreshToken: variant)
                XCTAssertEqual(lookup, canonicalLookup)
                if let lookup {
                    seen.insert(lookup)
                }
            }
        }

        XCTAssertEqual(seen.count, 50)
    }

    func testHashOutputsAreDifferentForDifferentCanonicalTokens() throws {
        var hashes = Set<String>()

        for _ in 0..<25 {
            let token = TokenGenerator.issueRefreshToken()
            let hash = try TokenGenerator.hashRefreshToken(token)
            XCTAssertFalse(hashes.contains(hash))
            hashes.insert(hash)
        }

        XCTAssertEqual(hashes.count, 25)
    }

    func testVerifyMatchesTrimmedTokenWhenHashCreatedFromPaddedToken() throws {
        for _ in 0..<25 {
            let token = TokenGenerator.issueRefreshToken()
            let padded = "  \(token)  "

            let hash = try TokenGenerator.hashRefreshToken(padded)
            XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
            XCTAssertTrue(try TokenGenerator.verifyRefreshToken(padded, matches: hash))
        }
    }

    func testVerifyDoesNotAcceptDifferentTokenEvenWithWhitespacePadding() throws {
        let first = TokenGenerator.issueRefreshToken()
        let second = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(first)

        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(second, matches: hash))
        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(" \(second) ", matches: hash))
    }

    func testLookupHashMatchesCanonicalAfterExtensiveWhitespaceWrapping() {
        let token = TokenGenerator.issueRefreshToken()
        let lookup = TokenGenerator.lookupHash(forRefreshToken: token)
        XCTAssertNotNil(lookup)

        let wrappers = [
            "\n\n\n",
            "\t\t",
            "\r\n",
            "   ",
            "\n\t \r\n"
        ]

        for left in wrappers {
            for right in wrappers {
                let candidate = "\(left)\(token)\(right)"
                XCTAssertEqual(TokenGenerator.lookupHash(forRefreshToken: candidate), lookup)
            }
        }
    }

    func testParseRejectsMalformedWhenWhitespaceInsertedIntoPrefix() {
        let body = String(repeating: "a", count: 43)
        let values = [
            "rt_v 1.\(body)",
            "rt_ v1.\(body)",
            "r t_v1.\(body)",
            "rt_v1 .\(body)",
            "rt_v1\t.\(body)"
        ]

        for value in values {
            XCTAssertNil(TokenGenerator.parseRefreshToken(value))
            XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: value))
        }
    }

    func testCanonicalTokenContractStillHoldsAtScale() throws {
        for _ in 0..<100 {
            let token = TokenGenerator.issueRefreshToken()
            guard let parsed = TokenGenerator.parseRefreshToken(token) else {
                return XCTFail("Expected issued token to parse")
            }
            XCTAssertEqual(parsed.version, "rt_v1")
            XCTAssertEqual(parsed.raw, token)
            XCTAssertEqual(parsed.body.count, 43)

            let hash = try TokenGenerator.hashRefreshToken(token)
            XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
            XCTAssertNotNil(TokenGenerator.lookupHash(forRefreshToken: token))
        }
    }
}
