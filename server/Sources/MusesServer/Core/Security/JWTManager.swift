import Foundation
import Vapor
import Crypto

/// JWT manager for access-token issuance and validation.
enum JWTManager {
    struct Configuration: Sendable {
        let issuer: String
        let audience: String
        let accessTokenTTLSeconds: Int
        let signingSecret: String
    }

    struct AccessTokenClaims: Codable, Sendable {
        let sub: String
        let sid: String
        let iss: String
        let aud: String
        let iat: Int
        let exp: Int
        let scope: [String]
        let ver: Int
    }

    enum ValidationError: Error {
        case malformedToken
        case issuerMismatch
        case audienceMismatch
        case expired
        case notYetValid
        case signatureMismatch
    }

    static func configuration() -> Configuration {
        let issuer = Environment.get("JWT_ISSUER")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let audience = Environment.get("JWT_AUDIENCE")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let ttl = Environment.get("JWT_ACCESS_TTL_SECONDS").flatMap(Int.init)
        let signingSecret = Environment.get("JWT_SIGNING_SECRET")?.trimmingCharacters(in: .whitespacesAndNewlines)

        return Configuration(
            issuer: (issuer?.isEmpty == false ? issuer! : "muses-server"),
            audience: (audience?.isEmpty == false ? audience! : "muses-ios"),
            accessTokenTTLSeconds: max(60, ttl ?? 900),
            signingSecret: (signingSecret?.isEmpty == false ? signingSecret! : "dev-signing-secret-change-me")
        )
    }

    static func issueAccessToken(
        userID: UUID,
        sessionID: UUID,
        scope: [String],
        now: Date = Date(),
        version: Int = 1,
        config: Configuration = configuration()
    ) throws -> String {
        let claims = makeAccessClaims(
            userID: userID,
            sessionID: sessionID,
            scope: scope,
            now: now,
            version: version,
            config: config
        )

        let headerData = try JSONEncoder().encode(["alg": "HS256", "typ": "JWT"])
        let payloadData = try JSONEncoder().encode(claims)
        let signingInput = "\(base64URLEncode(headerData)).\(base64URLEncode(payloadData))"
        let signature = hmacSHA256(input: signingInput, secret: config.signingSecret)

        return "\(signingInput).\(signature)"
    }

    static func validateAccessToken(
        _ token: String,
        now: Date = Date(),
        config: Configuration = configuration(),
        allowedClockSkewSeconds: Int = 30
    ) throws -> AccessTokenClaims {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { throw ValidationError.malformedToken }

        let signingInput = "\(parts[0]).\(parts[1])"
        let expectedSignature = hmacSHA256(input: signingInput, secret: config.signingSecret)
        guard expectedSignature == String(parts[2]) else {
            throw ValidationError.signatureMismatch
        }

        guard let payload = base64URLDecode(String(parts[1])) else { throw ValidationError.malformedToken }
        let claims = try JSONDecoder().decode(AccessTokenClaims.self, from: payload)
        try validate(claims: claims, now: now, config: config, allowedClockSkewSeconds: allowedClockSkewSeconds)
        return claims
    }

    static func makeAccessClaims(
        userID: UUID,
        sessionID: UUID,
        scope: [String],
        now: Date = Date(),
        version: Int = 1,
        config: Configuration = configuration()
    ) -> AccessTokenClaims {
        let issuedAt = Int(now.timeIntervalSince1970)
        let expiresAt = issuedAt + config.accessTokenTTLSeconds

        return AccessTokenClaims(
            sub: userID.uuidString,
            sid: sessionID.uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: issuedAt,
            exp: expiresAt,
            scope: scope,
            ver: max(1, version)
        )
    }

    static func validate(
        claims: AccessTokenClaims,
        now: Date = Date(),
        config: Configuration = configuration(),
        allowedClockSkewSeconds: Int = 30
    ) throws {
        if claims.iss != config.issuer { throw ValidationError.issuerMismatch }
        if claims.aud != config.audience { throw ValidationError.audienceMismatch }

        let unixNow = Int(now.timeIntervalSince1970)
        if claims.iat > unixNow + max(0, allowedClockSkewSeconds) {
            throw ValidationError.notYetValid
        }
        if claims.exp <= unixNow - max(0, allowedClockSkewSeconds) {
            throw ValidationError.expired
        }
    }

    private static func hmacSHA256(input: String, secret: String) -> String {
        let key = SymmetricKey(data: Data(secret.utf8))
        let signature = HMAC<SHA256>.authenticationCode(for: Data(input.utf8), using: key)
        return base64URLEncode(Data(signature))
    }

    private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func base64URLDecode(_ encoded: String) -> Data? {
        var candidate = encoded.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let remainder = candidate.count % 4
        if remainder > 0 {
            candidate.append(String(repeating: "=", count: 4 - remainder))
        }
        return Data(base64Encoded: candidate)
    }
}
