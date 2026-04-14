import Foundation
import XCTest
import Crypto
@testable import MusesServer

final class JWTManagerTests: XCTestCase {
    func testMakeAccessClaimsUsesConfiguredIssuerAudienceAndTTL() {
        let config = JWTManager.Configuration(
            issuer: "issuer-a",
            audience: "audience-a",
            accessTokenTTLSeconds: 600,
            signingSecret: "test-secret"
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
                config: .init(
                    issuer: "muses-server",
                    audience: "muses-ios",
                    accessTokenTTLSeconds: 900,
                    signingSecret: "test-secret"
                )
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
                config: .init(
                    issuer: "muses-server",
                    audience: "muses-ios",
                    accessTokenTTLSeconds: 900,
                    signingSecret: "test-secret"
                )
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

    func testIssuedTokenContainsConfiguredKeyIDHeader() throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-v3"
        )

        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: config
        )

        let parts = token.split(separator: ".")
        XCTAssertEqual(parts.count, 3)

        let headerJSON = try decodeJWTPart(String(parts[0]))
        XCTAssertTrue(headerJSON.contains(#""kid":"kid-v3""#))
        XCTAssertTrue(headerJSON.contains(#""alg":"HS256""#))
    }

    func testValidateAccessTokenAcceptsRotatedPreviousKey() throws {
        let legacyConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "legacy-secret",
            signingKeyID: "kid-v1"
        )
        let rotatedConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-v2",
            previousSecretsByKeyID: ["kid-v1": "legacy-secret"]
        )

        let token = try JWTManager.issueAccessToken(
            userID: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
            sessionID: UUID(uuidString: "66666666-6666-6666-6666-666666666666")!,
            scope: ["auth:read"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: legacyConfig
        )

        let claims = try JWTManager.validateAccessToken(
            token,
            now: Date(timeIntervalSince1970: 1_700_000_100),
            config: rotatedConfig
        )

        XCTAssertEqual(claims.sub, "55555555-5555-5555-5555-555555555555")
        XCTAssertEqual(claims.sid, "66666666-6666-6666-6666-666666666666")
    }

    func testValidateAccessTokenRejectsUnknownKidWithUnknownKeyID() throws {
        let legacyConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "legacy-secret",
            signingKeyID: "kid-old"
        )
        let rotatedConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-new",
            previousSecretsByKeyID: [:]
        )

        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:read"],
            config: legacyConfig
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: rotatedConfig)) { error in
            guard case JWTManager.ValidationError.unknownKeyID = error else {
                return XCTFail("Expected unknownKeyID, got \(error)")
            }
        }
    }

    func testValidateAccessTokenRejectsMissingKid() throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "fallback-secret",
            signingKeyID: "kid-current"
        )
        let token = try issueTokenWithoutKidHeader(
            userID: UUID(uuidString: "77777777-7777-7777-7777-777777777777")!,
            sessionID: UUID(uuidString: "88888888-8888-8888-8888-888888888888")!,
            scope: ["auth:legacy"],
            config: config,
            now: Date(timeIntervalSince1970: 1_700_000_000)
        )

        XCTAssertThrowsError(
            try JWTManager.validateAccessToken(
                token,
                now: Date(timeIntervalSince1970: 1_700_000_001),
                config: config
            )
        ) { error in
            guard case JWTManager.ValidationError.missingKeyID = error else {
                return XCTFail("Expected missingKeyID, got \(error)")
            }
        }
    }

    func testIssueAccessTokenRejectsInvalidSigningKeyID() {
        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid with spaces"
        )

        XCTAssertThrowsError(
            try JWTManager.issueAccessToken(
                userID: UUID(),
                sessionID: UUID(),
                scope: ["auth:full"],
                config: invalidConfig
            )
        ) { error in
            guard case JWTManager.ValidationError.invalidKeyID = error else {
                return XCTFail("Expected invalidKeyID, got \(error)")
            }
        }
    }

    func testValidateAccessTokenRejectsUnknownKidEvenIfSignatureMatchesActiveSecret() throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: [:]
        )

        let token = try issueTokenWithExplicitHeader(
            header: ["alg": "HS256", "typ": "JWT", "kid": "kid-unknown"],
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            secret: config.signingSecret,
            config: config,
            now: Date(timeIntervalSince1970: 1_700_000_000)
        )

        XCTAssertThrowsError(
            try JWTManager.validateAccessToken(
                token,
                now: Date(timeIntervalSince1970: 1_700_000_001),
                config: config
            )
        ) { error in
            guard case JWTManager.ValidationError.unknownKeyID = error else {
                return XCTFail("Expected unknownKeyID, got \(error)")
            }
        }
    }

    func testValidateAccessTokenRejectsInvalidKidCharacters() throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active"
        )

        let token = try issueTokenWithExplicitHeader(
            header: ["alg": "HS256", "typ": "JWT", "kid": "kid invalid"],
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            secret: config.signingSecret,
            config: config,
            now: Date(timeIntervalSince1970: 1_700_000_000)
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: config)) { error in
            guard case JWTManager.ValidationError.invalidKeyID = error else {
                return XCTFail("Expected invalidKeyID, got \(error)")
            }
        }
    }

    func testClassifyValidationFailureMapsTokenIntegrityErrors() {
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.malformedToken),
            .tokenIntegrity
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.missingKeyID),
            .tokenIntegrity
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.unsupportedAlgorithm),
            .tokenIntegrity
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.unsupportedType),
            .tokenIntegrity
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidKeyID),
            .tokenIntegrity
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.unknownKeyID),
            .tokenIntegrity
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.signatureMismatch),
            .tokenIntegrity
        )
    }

    func testClassifyValidationFailureMapsClaimsErrors() {
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidSubject),
            .tokenClaims
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidSession),
            .tokenClaims
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidVersion),
            .tokenClaims
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidScope),
            .tokenClaims
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.issuerMismatch),
            .tokenClaims
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.audienceMismatch),
            .tokenClaims
        )
    }

    func testClassifyValidationFailureMapsTimingErrors() {
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.expired),
            .tokenTiming
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.notYetValid),
            .tokenTiming
        )
    }

    func testClassifyValidationFailureMapsConfigurationErrors() {
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidSigningSecret),
            .configuration
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidPreviousKeyID),
            .configuration
        )
        XCTAssertEqual(
            JWTManager.classifyValidationFailure(JWTManager.ValidationError.invalidPreviousSigningSecret),
            .configuration
        )
    }

    func testClassifyValidationFailureMapsUnknownErrors() {
        struct NonJWTError: Error {}

        XCTAssertEqual(
            JWTManager.classifyValidationFailure(NonJWTError()),
            .unknown
        )
    }

    func testValidationFailureKindTelemetryLabelsAreStable() {
        XCTAssertEqual(JWTManager.ValidationFailureKind.tokenIntegrity.telemetryLabel, "token_integrity")
        XCTAssertEqual(JWTManager.ValidationFailureKind.tokenClaims.telemetryLabel, "token_claims")
        XCTAssertEqual(JWTManager.ValidationFailureKind.tokenTiming.telemetryLabel, "token_timing")
        XCTAssertEqual(JWTManager.ValidationFailureKind.configuration.telemetryLabel, "configuration")
        XCTAssertEqual(JWTManager.ValidationFailureKind.unknown.telemetryLabel, "unknown")
    }

    func testValidationFailureCodeMapsAllKnownValidationErrors() {
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.malformedToken), "malformed_token")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.missingKeyID), "missing_key_id")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.unsupportedAlgorithm), "unsupported_algorithm")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.unsupportedType), "unsupported_type")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidKeyID), "invalid_key_id")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.unknownKeyID), "unknown_key_id")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidSigningSecret), "invalid_signing_secret")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidPreviousKeyID), "invalid_previous_key_id")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidPreviousSigningSecret), "invalid_previous_signing_secret")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidSubject), "invalid_subject")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidSession), "invalid_session")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidVersion), "invalid_version")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.invalidScope), "invalid_scope")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.issuerMismatch), "issuer_mismatch")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.audienceMismatch), "audience_mismatch")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.expired), "expired")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.notYetValid), "not_yet_valid")
        XCTAssertEqual(JWTManager.validationFailureCode(JWTManager.ValidationError.signatureMismatch), "signature_mismatch")
    }

    func testValidationFailureCodeReturnsUnknownForNonJWTError() {
        struct NonJWTError: Error {}

        XCTAssertEqual(
            JWTManager.validationFailureCode(NonJWTError()),
            "unknown_error"
        )
    }

    private func decodeJWTPart(_ encoded: String) throws -> String {
        var candidate = encoded
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = candidate.count % 4
        if remainder > 0 {
            candidate.append(String(repeating: "=", count: 4 - remainder))
        }

        guard let data = Data(base64Encoded: candidate) else {
            XCTFail("Unable to decode base64 URL data")
            return ""
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func issueTokenWithoutKidHeader(
        userID: UUID,
        sessionID: UUID,
        scope: [String],
        config: JWTManager.Configuration,
        now: Date
    ) throws -> String {
        let claims = JWTManager.makeAccessClaims(
            userID: userID,
            sessionID: sessionID,
            scope: scope,
            now: now,
            config: config
        )

        let headerData = try JSONSerialization.data(
            withJSONObject: ["alg": "HS256", "typ": "JWT"],
            options: [.sortedKeys]
        )
        let payloadData = try JSONEncoder().encode(claims)
        let encodedHeader = base64URLEncode(headerData)
        let encodedPayload = base64URLEncode(payloadData)
        let signingInput = "\(encodedHeader).\(encodedPayload)"
        let signature = hmacSHA256(input: signingInput, secret: config.signingSecret)
        return "\(signingInput).\(signature)"
    }

    private func issueTokenWithExplicitHeader(
        header: [String: String],
        userID: UUID,
        sessionID: UUID,
        scope: [String],
        secret: String,
        config: JWTManager.Configuration,
        now: Date
    ) throws -> String {
        let claims = JWTManager.makeAccessClaims(
            userID: userID,
            sessionID: sessionID,
            scope: scope,
            now: now,
            config: config
        )

        let headerData = try JSONSerialization.data(
            withJSONObject: header,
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
