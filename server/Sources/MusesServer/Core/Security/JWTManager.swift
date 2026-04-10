import Foundation
import Vapor

/// JWT manager skeleton for Phase 1 (D4).
///
/// This round focuses on claim construction + validation rules.
/// Signing/parsing integration is intentionally deferred to the next slice.
enum JWTManager {
    struct Configuration: Sendable {
        let issuer: String
        let audience: String
        let accessTokenTTLSeconds: Int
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
        case issuerMismatch
        case audienceMismatch
        case expired
        case notYetValid
    }

    static func configuration() -> Configuration {
        let issuer = Environment.get("JWT_ISSUER")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let audience = Environment.get("JWT_AUDIENCE")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let ttl = Environment.get("JWT_ACCESS_TTL_SECONDS").flatMap(Int.init)

        return Configuration(
            issuer: (issuer?.isEmpty == false ? issuer! : "muses-server"),
            audience: (audience?.isEmpty == false ? audience! : "muses-ios"),
            accessTokenTTLSeconds: max(60, ttl ?? 900)
        )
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
}
