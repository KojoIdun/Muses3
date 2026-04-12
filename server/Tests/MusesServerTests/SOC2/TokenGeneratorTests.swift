import XCTest
@testable import MusesServer

final class TokenGeneratorTests: XCTestCase {
    func testIssueSessionHandleUsesExpectedPrefixAndBodyFormat() {
        let handle = TokenGenerator.issueSessionHandle()
        XCTAssertTrue(handle.hasPrefix("ssh_v1."))

        let parsed = TokenGenerator.parseSessionHandle(handle)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.version, "ssh_v1")
        XCTAssertEqual(parsed?.raw, handle)
    }

    func testIssueSessionHandleProducesUniqueValuesAcrossCalls() {
        let first = TokenGenerator.issueSessionHandle()
        let second = TokenGenerator.issueSessionHandle()
        XCTAssertNotEqual(first, second)
    }

    func testParseSessionHandleRejectsLegacySessionTokenShape() {
        XCTAssertNil(TokenGenerator.parseSessionHandle("legacy-session-token"))
        XCTAssertNil(TokenGenerator.parseSessionHandle("dGhpcy1pcy1iYXNlNjQ="))
    }

    func testParseSessionHandleRejectsWrongPrefixAndMalformedBody() {
        XCTAssertNil(TokenGenerator.parseSessionHandle("rt_v1.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"))
        XCTAssertNil(TokenGenerator.parseSessionHandle("ssh_v1.abc"))
        XCTAssertNil(TokenGenerator.parseSessionHandle("ssh_v1.invalid+chars________________________________"))
        XCTAssertNil(TokenGenerator.parseSessionHandle("ssh_v1.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"))
    }

    func testParseSessionHandleRejectsWhitespaceOnlyOrWrappedInput() {
        XCTAssertNil(TokenGenerator.parseSessionHandle("   "))

        let issued = TokenGenerator.issueSessionHandle()
        let wrapped = "  \(issued)\n"
        let parsed = TokenGenerator.parseSessionHandle(wrapped)
        XCTAssertEqual(parsed?.raw, issued)
    }

    func testDefaultExpiryIsInFuture() {
        let expiry = TokenGenerator.defaultExpiry()
        XCTAssertGreaterThan(expiry, Date())
    }

    func testIssueRefreshTokenUsesExpectedPrefixAndNonEmptyBody() {
        let token = TokenGenerator.issueRefreshToken()
        XCTAssertTrue(token.hasPrefix("rt_v1."))

        let parts = token.split(separator: ".")
        XCTAssertEqual(parts.count, 2)
        XCTAssertFalse(parts[1].isEmpty)
    }

    func testIssueRefreshTokenProducesUniqueValuesAcrossCalls() {
        let first = TokenGenerator.issueRefreshToken()
        let second = TokenGenerator.issueRefreshToken()
        XCTAssertNotEqual(first, second)
    }

    func testRefreshAndSessionFormatsDoNotCrossParse() {
        let refresh = TokenGenerator.issueRefreshToken()
        let session = TokenGenerator.issueSessionHandle()

        XCTAssertNil(TokenGenerator.parseSessionHandle(refresh))
        XCTAssertNil(TokenGenerator.parseRefreshToken(session))
    }

    func testHashAndVerifyRefreshTokenRoundTrip() throws {
        let token = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        XCTAssertNotEqual(hash, token)
        XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
    }

    func testVerifyRefreshTokenRejectsDifferentToken() throws {
        let token = TokenGenerator.issueRefreshToken()
        let other = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(other, matches: hash))
    }

    func testHashRefreshTokenRejectsWhitespaceInput() {
        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken("   ")) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort for empty token input")
            }
            XCTAssertEqual(abort.status, .badRequest)
        }
    }

    func testVerifyRefreshTokenRejectsWhitespaceInput() throws {
        let token = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        XCTAssertFalse(try TokenGenerator.verifyRefreshToken("   ", matches: hash))
    }

    func testIssueHashedRefreshTokenPairReturnsVerifiablePair() throws {
        let pair = try TokenGenerator.issueHashedRefreshTokenPair()

        XCTAssertFalse(pair.plaintextToken.isEmpty)
        XCTAssertFalse(pair.hashedToken.isEmpty)
        XCTAssertNotEqual(pair.plaintextToken, pair.hashedToken)

        let valid = try TokenGenerator.verifyRefreshToken(pair.plaintextToken, matches: pair.hashedToken)
        XCTAssertTrue(valid)
    }
}
