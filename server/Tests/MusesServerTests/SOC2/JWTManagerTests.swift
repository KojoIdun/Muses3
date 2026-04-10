import Foundation
import XCTest
@testable import MusesServer

final class JWTManagerTests: XCTestCase {
    func testMakeAccessClaimsUsesConfiguredIssuerAudienceAndTTL() {
        let config = JWTManager.Configuration(
            issuer: "issuer-a",
            audience: "audience-a",
            accessTokenTTLSeconds: 600
        )

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let claims = JWTManager.makeAccessClaims(
            userID: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            sessionID: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            scope: ["auth:read"],
            now: now,
            version: 2,
            config: config
        )

        XCTAssertEqual(claims.iss, "issuer-a")
        XCTAssertEqual(claims.aud, "audience-a")
        XCTAssertEqual(claims.iat, 1_700_000_000)
        XCTAssertEqual(claims.exp, 1_700_000_600)
        XCTAssertEqual(claims.ver, 2)
    }

    func testValidateRejectsIssuerMismatch() {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: "wrong-issuer",
            aud: "muses-ios",
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:read"],
            ver: 1
        )

        XCTAssertThrowsError(
            try JWTManager.validate(
                claims: claims,
                now: Date(timeIntervalSince1970: 1_700_000_100),
                config: .init(issuer: "muses-server", audience: "muses-ios", accessTokenTTLSeconds: 900)
            )
        )
    }

    func testValidateRejectsExpiredClaims() {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: "muses-server",
            aud: "muses-ios",
            iat: 1_700_000_000,
            exp: 1_700_000_010,
            scope: ["auth:read"],
            ver: 1
        )

        XCTAssertThrowsError(
            try JWTManager.validate(
                claims: claims,
                now: Date(timeIntervalSince1970: 1_700_000_100),
                config: .init(issuer: "muses-server", audience: "muses-ios", accessTokenTTLSeconds: 900)
            )
        )
    }

    func testIssueAndValidateAccessTokenRoundTrip() throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "test-secret"
        )

        let token = try JWTManager.issueAccessToken(
            userID: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            sessionID: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )

        let claims = try JWTManager.validateAccessToken(
            token,
            now: Date(timeIntervalSince1970: 1_700_000_100),
            config: config
        )

        XCTAssertEqual(claims.sub, "33333333-3333-3333-3333-333333333333")
        XCTAssertEqual(claims.aud, "muses-ios")
    }

    func testValidateAccessTokenRejectsTamperedSignature() {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "test-secret"
        )

        let token = try! JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: config
        )
        let tampered = token + "x"

        XCTAssertThrowsError(try JWTManager.validateAccessToken(tampered, config: config))
    }

}
