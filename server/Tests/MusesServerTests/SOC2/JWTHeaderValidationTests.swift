import Foundation
import XCTest
import Crypto
@testable import MusesServer

final class JWTHeaderValidationTests: XCTestCase {
    private let baseConfig = JWTManager.Configuration(
        issuer: "muses-server",
        audience: "muses-ios",
        accessTokenTTLSeconds: 900,
        signingSecret: "active-secret",
        signingKeyID: "kid-active",
        previousSecretsByKeyID: ["kid-legacy": "legacy-secret"]
    )

    func testValidateRejectsUnsupportedAlgorithmNone() throws {
        let token = try issueToken(
            header: ["alg": "none", "typ": "JWT", "kid": "kid-active"],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.unsupportedAlgorithm = error else {
                return XCTFail("Expected unsupportedAlgorithm, got \(error)")
            }
        }
    }

    func testValidateRejectsUnsupportedAlgorithmHS512() throws {
        let token = try issueToken(
            header: ["alg": "HS512", "typ": "JWT", "kid": "kid-active"],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.unsupportedAlgorithm = error else {
                return XCTFail("Expected unsupportedAlgorithm, got \(error)")
            }
        }
    }

    func testValidateRejectsMissingAlgorithm() throws {
        let token = try issueToken(
            header: ["typ": "JWT", "kid": "kid-active"],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.unsupportedAlgorithm = error else {
                return XCTFail("Expected unsupportedAlgorithm, got \(error)")
            }
        }
    }

    func testValidateRejectsUnsupportedTokenType() throws {
        let token = try issueToken(
            header: ["alg": "HS256", "typ": "JWS", "kid": "kid-active"],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.unsupportedType = error else {
                return XCTFail("Expected unsupportedType, got \(error)")
            }
        }
    }

    func testValidateRejectsMissingTokenType() throws {
        let token = try issueToken(
            header: ["alg": "HS256", "kid": "kid-active"],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.unsupportedType = error else {
                return XCTFail("Expected unsupportedType, got \(error)")
            }
        }
    }

    func testValidateUsesTrimmedKidForPreviousSecretLookup() throws {
        let legacyConfig = JWTManager.Configuration(
            issuer: baseConfig.issuer,
            audience: baseConfig.audience,
            accessTokenTTLSeconds: baseConfig.accessTokenTTLSeconds,
            signingSecret: "legacy-secret",
            signingKeyID: "kid-legacy"
        )

        let token = try issueToken(
            header: ["alg": "HS256", "typ": "JWT", "kid": "  kid-legacy  "],
            secret: legacyConfig.signingSecret,
            config: legacyConfig
        )

        let claims = try JWTManager.validateAccessToken(
            token,
            now: Date(timeIntervalSince1970: 1_700_000_100),
            config: baseConfig
        )

        XCTAssertEqual(claims.iss, baseConfig.issuer)
        XCTAssertEqual(claims.aud, baseConfig.audience)
    }

    func testValidateRejectsKidWithIllegalCharacters() throws {
        let token = try issueToken(
            header: ["alg": "HS256", "typ": "JWT", "kid": "kid with spaces"],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.invalidKeyID = error else {
                return XCTFail("Expected invalidKeyID, got \(error)")
            }
        }
    }

    func testValidateRejectsUnknownKidBeforeSignatureFallback() throws {
        let unknownKidToken = try issueToken(
            header: ["alg": "HS256", "typ": "JWT", "kid": "kid-unknown"],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(unknownKidToken, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.unknownKeyID = error else {
                return XCTFail("Expected unknownKeyID, got \(error)")
            }
        }
    }

    func testValidateRejectsOversizedKid() throws {
        let oversizedKid = String(repeating: "a", count: 129)
        let token = try issueToken(
            header: ["alg": "HS256", "typ": "JWT", "kid": oversizedKid],
            secret: baseConfig.signingSecret,
            config: baseConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.invalidKeyID = error else {
                return XCTFail("Expected invalidKeyID, got \(error)")
            }
        }
    }

    func testValidateRejectsMalformedHeaderPayload() throws {
        let payloadClaims = JWTManager.makeAccessClaims(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:read"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: baseConfig
        )

        let payloadData = try JSONEncoder().encode(payloadClaims)
        let encodedHeader = base64URLEncode(Data("not-json".utf8))
        let encodedPayload = base64URLEncode(payloadData)
        let signingInput = "\(encodedHeader).\(encodedPayload)"
        let signature = hmacSHA256(input: signingInput, secret: baseConfig.signingSecret)
        let token = "\(signingInput).\(signature)"

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.malformedToken = error else {
                return XCTFail("Expected malformedToken, got \(error)")
            }
        }
    }

    func testValidateRejectsInvalidBase64Header() {
        let token = "@@@.@@@.@@@"

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: baseConfig)) { error in
            guard case JWTManager.ValidationError.malformedToken = error else {
                return XCTFail("Expected malformedToken, got \(error)")
            }
        }
    }

    func testValidateRejectsFutureIssuedAtBeyondSkew() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: baseConfig.issuer,
            aud: baseConfig.audience,
            iat: Int(now.timeIntervalSince1970) + 120,
            exp: Int(now.timeIntervalSince1970) + 900,
            scope: ["auth:read"],
            ver: 1
        )

        let token = try issueToken(
            header: ["alg": "HS256", "typ": "JWT", "kid": "kid-active"],
            claims: claims,
            secret: baseConfig.signingSecret
        )

        XCTAssertThrowsError(
            try JWTManager.validateAccessToken(
                token,
                now: now,
                config: baseConfig,
                allowedClockSkewSeconds: 30
            )
        ) { error in
            guard case JWTManager.ValidationError.notYetValid = error else {
                return XCTFail("Expected notYetValid, got \(error)")
            }
        }
    }

    func testValidateAcceptsFutureIssuedAtWithinSkew() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: baseConfig.issuer,
            aud: baseConfig.audience,
            iat: Int(now.timeIntervalSince1970) + 10,
            exp: Int(now.timeIntervalSince1970) + 900,
            scope: ["auth:read"],
            ver: 1
        )

        let token = try issueToken(
            header: ["alg": "HS256", "typ": "JWT", "kid": "kid-active"],
            claims: claims,
            secret: baseConfig.signingSecret
        )

        _ = try JWTManager.validateAccessToken(
            token,
            now: now,
            config: baseConfig,
            allowedClockSkewSeconds: 30
        )
    }

    private func issueToken(
        header: [String: String],
        secret: String,
        config: JWTManager.Configuration
    ) throws -> String {
        let claims = JWTManager.makeAccessClaims(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:read"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )

        return try issueToken(header: header, claims: claims, secret: secret)
    }

    private func issueToken(
        header: [String: String],
        claims: JWTManager.AccessTokenClaims,
        secret: String
    ) throws -> String {
        let headerData = try JSONSerialization.data(withJSONObject: header, options: [.sortedKeys])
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
