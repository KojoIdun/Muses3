import Foundation
import XCTest
import Crypto
import XCTVapor
@testable import MusesServer

final class JWTClaimValidationTests: XCTestCase {
    private let config = JWTManager.Configuration(
        issuer: "muses-server",
        audience: "muses-ios",
        accessTokenTTLSeconds: 900,
        signingSecret: "jwt-claim-secret",
        signingKeyID: "kid-active"
    )

    func testValidateRejectsInvalidSubjectUUID() {
        let claims = JWTManager.AccessTokenClaims(
            sub: "not-a-uuid",
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full"],
            ver: 1
        )

        XCTAssertThrowsError(try JWTManager.validate(claims: claims, config: config)) { error in
            guard case JWTManager.ValidationError.invalidSubject = error else {
                return XCTFail("Expected invalidSubject, got \(error)")
            }
        }
    }

    func testValidateRejectsInvalidSessionUUID() {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: "bad-session-id",
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full"],
            ver: 1
        )

        XCTAssertThrowsError(try JWTManager.validate(claims: claims, config: config)) { error in
            guard case JWTManager.ValidationError.invalidSession = error else {
                return XCTFail("Expected invalidSession, got \(error)")
            }
        }
    }

    func testValidateRejectsInvalidVersion() {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full"],
            ver: 0
        )

        XCTAssertThrowsError(try JWTManager.validate(claims: claims, config: config)) { error in
            guard case JWTManager.ValidationError.invalidVersion = error else {
                return XCTFail("Expected invalidVersion, got \(error)")
            }
        }
    }

    func testValidateRejectsScopeEntriesContainingOnlyWhitespace() {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full", "   "],
            ver: 1
        )

        XCTAssertThrowsError(try JWTManager.validate(claims: claims, config: config)) { error in
            guard case JWTManager.ValidationError.invalidScope = error else {
                return XCTFail("Expected invalidScope, got \(error)")
            }
        }
    }

    func testValidateRejectsScopeEntriesLongerThanLimit() {
        let tooLongScope = String(repeating: "a", count: 129)
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: [tooLongScope],
            ver: 1
        )

        XCTAssertThrowsError(try JWTManager.validate(claims: claims, config: config)) { error in
            guard case JWTManager.ValidationError.invalidScope = error else {
                return XCTFail("Expected invalidScope, got \(error)")
            }
        }
    }

    func testValidateAllowsEmptyScopeForBackwardCompatibility() throws {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: [],
            ver: 1
        )

        XCTAssertNoThrow(try JWTManager.validate(claims: claims, config: config))
    }

    func testValidateAccessTokenRejectsInvalidSubjectEvenWithValidSignature() throws {
        let claims = JWTManager.AccessTokenClaims(
            sub: "not-a-uuid",
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full"],
            ver: 1
        )

        let token = try issueSignedToken(claims: claims, secret: config.signingSecret)

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: config)) { error in
            guard case JWTManager.ValidationError.invalidSubject = error else {
                return XCTFail("Expected invalidSubject, got \(error)")
            }
        }
    }

    func testValidateAccessTokenRejectsInvalidSessionEvenWithValidSignature() throws {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: "not-a-uuid",
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full"],
            ver: 1
        )

        let token = try issueSignedToken(claims: claims, secret: config.signingSecret)

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: config)) { error in
            guard case JWTManager.ValidationError.invalidSession = error else {
                return XCTFail("Expected invalidSession, got \(error)")
            }
        }
    }

    func testValidateAccessTokenRejectsInvalidScopeEvenWithValidSignature() throws {
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full", ""],
            ver: 1
        )

        let token = try issueSignedToken(claims: claims, secret: config.signingSecret)

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: config)) { error in
            guard case JWTManager.ValidationError.invalidScope = error else {
                return XCTFail("Expected invalidScope, got \(error)")
            }
        }
    }

    func testValidateAccessTokenAcceptsValidClaims() throws {
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )

        let claims = try JWTManager.validateAccessToken(
            token,
            now: Date(timeIntervalSince1970: 1_700_000_100),
            config: config
        )

        XCTAssertEqual(claims.iss, config.issuer)
        XCTAssertEqual(claims.aud, config.audience)
        XCTAssertEqual(claims.scope, ["auth:full"])
    }

    func testMiddlewareIgnoresTokenWithInvalidSessionClaim() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(JWTAccessTokenAuthMiddleware(config: config))
        app.get("probe") { req -> String in
            req.authenticatedActor.isAuthenticated ? "yes" : "no"
        }

        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: "bad-session-id",
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_900,
            scope: ["auth:full"],
            ver: 1
        )
        let token = try issueSignedToken(claims: claims, secret: config.signingSecret)

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.body.string, "no")
        })
    }

    private func issueSignedToken(
        claims: JWTManager.AccessTokenClaims,
        secret: String
    ) throws -> String {
        let headerData = try JSONSerialization.data(
            withJSONObject: [
                "alg": "HS256",
                "typ": "JWT",
                "kid": config.signingKeyID
            ],
            options: [.sortedKeys]
        )
        let payloadData = try JSONEncoder().encode(claims)
        let encodedHeader = base64URLEncode(headerData)
        let encodedPayload = base64URLEncode(payloadData)
        let signingInput = "\(encodedHeader).\(encodedPayload)"
        let signature = hmacSHA256(input: signingInput, secret: secret)

        return "\(signingInput).\(signature)"
    }

    private func hmacSHA256(input: String, secret: String) -> String {
        let key = SymmetricKey(data: Data(secret.utf8))
        let signature = HMAC<SHA256>.authenticationCode(for: Data(input.utf8), using: key)
        return base64URLEncode(Data(signature))
    }

    private func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
