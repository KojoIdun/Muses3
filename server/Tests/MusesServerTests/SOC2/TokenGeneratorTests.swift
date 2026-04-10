import XCTest
@testable import MusesServer

final class TokenGeneratorTests: XCTestCase {
    func testMakeSessionTokenReturnsOpaqueNonEmptyValue() throws {
        let token = try TokenGenerator.makeSessionToken()
        XCTAssertFalse(token.isEmpty)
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
