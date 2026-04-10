import Foundation
import XCTest
import Vapor
@testable import MusesServer

final class RefreshTokenParserSecurityTests: XCTestCase {
    func testParserAcceptsCanonicalIssuedTokenAndDecodedEntropySize() {
        let token = TokenGenerator.issueRefreshToken()
        let parsed = TokenGenerator.parseRefreshToken(token)

        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.version, "rt_v1")
        XCTAssertEqual(parsed?.raw, token)
        XCTAssertEqual(parsed?.body.count, 43)
    }

    func testParserRejectsTokenWithValidCharactersButWrongDecodedByteCountShort() {
        // 1 decoded byte => base64url body length ~2 chars.
        let shortBody = "AQ"
        let token = "rt_v1.\(shortBody)"

        let parsed = TokenGenerator.parseRefreshToken(token)
        XCTAssertNil(parsed)
    }

    func testParserRejectsTokenWithValidCharactersButWrongDecodedByteCountLong() {
        // 33 bytes encoded as base64url should decode, but entropy should be exactly 32.
        let bytes = [UInt8](repeating: 0x41, count: 33)
        let body = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let token = "rt_v1.\(body)"

        let parsed = TokenGenerator.parseRefreshToken(token)
        XCTAssertNil(parsed)
    }

    func testParserRejectsMalformedBase64EvenIfAlphabetLooksValid() {
        // Crafted body with URL-safe alphabet that fails proper base64 decoding alignment.
        let token = "rt_v1.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

        // Token may decode but must be exactly 32 bytes; this body is intentionally oversized.
        let parsed = TokenGenerator.parseRefreshToken(token)
        XCTAssertNil(parsed)
    }

    func testParserRejectsBodyWithPaddingCharacter() {
        let token = "rt_v1." + String(repeating: "a", count: 42) + "="
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsBodyWithSlashCharacter() {
        let token = "rt_v1." + String(repeating: "a", count: 42) + "/"
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsBodyWithPlusCharacter() {
        let token = "rt_v1." + String(repeating: "a", count: 42) + "+"
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsBodyContainingDot() {
        let token = "rt_v1.abc.def"
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsTokenWithoutPrefixSeparator() {
        let token = "rt_v1" + String(repeating: "a", count: 43)
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsTokenWithDifferentVersionPrefix() {
        let token = "rt_v2." + String(repeating: "a", count: 43)
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParserRejectsTokenWithLeadingOrTrailingInternalWhitespaceInBody() {
        let token = "rt_v1. " + String(repeating: "a", count: 43)
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))

        let token2 = "rt_v1." + String(repeating: "a", count: 43) + " "
        XCTAssertNil(TokenGenerator.parseRefreshToken(token2))
    }

    func testLookupHashReturnsNilForDecodedEntropyMismatch() {
        let body = Data([0x01, 0x02]).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let token = "rt_v1.\(body)"

        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: token))
    }

    func testHashRefreshTokenRejectsDecodedEntropyMismatch() {
        let body = Data([0x01, 0x02]).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let token = "rt_v1.\(body)"

        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(token)) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort for invalid format")
            }
            XCTAssertEqual(abort.status, .badRequest)
            XCTAssertEqual(abort.reason, "Refresh token format is invalid")
        }
    }

    func testVerifyRefreshTokenReturnsFalseForDecodedEntropyMismatch() throws {
        let validToken = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(validToken)

        let invalidBody = Data([0x01, 0x02]).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let invalidToken = "rt_v1.\(invalidBody)"

        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(invalidToken, matches: hash))
    }

    func testParserRemainsStableAcrossMultipleIssuedSamples() {
        for _ in 0..<50 {
            let token = TokenGenerator.issueRefreshToken()
            let parsed = TokenGenerator.parseRefreshToken(token)
            XCTAssertNotNil(parsed)
            XCTAssertEqual(parsed?.version, "rt_v1")
            XCTAssertEqual(parsed?.raw, token)
            XCTAssertEqual(parsed?.body.count, 43)
        }
    }

    func testParserAcceptsTrimmedOuterWhitespaceButNotInnerWhitespace() {
        let token = TokenGenerator.issueRefreshToken()
        let wrapped = "  \(token)  "
        let parsed = TokenGenerator.parseRefreshToken(wrapped)
        XCTAssertEqual(parsed?.raw, token)

        let components = token.split(separator: ".")
        XCTAssertEqual(components.count, 2)
        let invalidInner = "rt_v1.\(components[1]) \n"
        XCTAssertNil(TokenGenerator.parseRefreshToken(invalidInner))
    }
}
