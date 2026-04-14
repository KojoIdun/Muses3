import Foundation
import Vapor
import Crypto

/// JWT manager for access-token issuance and validation.
enum JWTManager {
    enum StartupValidationMode: Equatable {
        case off
        case warn
        case fail
    }

    struct Configuration: Sendable {
        let issuer: String
        let audience: String
        let accessTokenTTLSeconds: Int
        let signingSecret: String
        let signingKeyID: String
        let previousSecretsByKeyID: [String: String]

        init(
            issuer: String,
            audience: String,
            accessTokenTTLSeconds: Int,
            signingSecret: String = "dev-signing-secret-change-me",
            signingKeyID: String = "default",
            previousSecretsByKeyID: [String: String] = [:]
        ) {
            self.issuer = issuer
            self.audience = audience
            self.accessTokenTTLSeconds = accessTokenTTLSeconds
            self.signingSecret = signingSecret
            self.signingKeyID = signingKeyID
            self.previousSecretsByKeyID = previousSecretsByKeyID
        }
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
        case missingKeyID
        case unsupportedAlgorithm
        case unsupportedType
        case invalidKeyID
        case unknownKeyID
        case invalidSigningSecret
        case invalidPreviousKeyID
        case invalidPreviousSigningSecret
        case invalidSubject
        case invalidSession
        case invalidVersion
        case invalidScope
        case issuerMismatch
        case audienceMismatch
        case expired
        case notYetValid
        case signatureMismatch
    }

    enum ValidationFailureKind: Equatable {
        case tokenIntegrity
        case tokenClaims
        case tokenTiming
        case configuration
        case unknown

        var telemetryLabel: String {
            switch self {
            case .tokenIntegrity:
                return "token_integrity"
            case .tokenClaims:
                return "token_claims"
            case .tokenTiming:
                return "token_timing"
            case .configuration:
                return "configuration"
            case .unknown:
                return "unknown"
            }
        }
    }

    static func configuration() -> Configuration {
        return Configuration(
            issuer: AppConfig.Auth.JWT.issuer,
            audience: AppConfig.Auth.JWT.audience,
            accessTokenTTLSeconds: AppConfig.Auth.JWT.accessTokenTTLSeconds,
            signingSecret: AppConfig.Auth.JWT.activeSigningSecret,
            signingKeyID: AppConfig.Auth.JWT.activeKeyID,
            previousSecretsByKeyID: AppConfig.Auth.JWT.previousSecretsByKeyID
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
        let validatedConfig = try validatedConfiguration(config)

        guard isKeyIDValid(validatedConfig.signingKeyID) else {
            throw ValidationError.invalidKeyID
        }

        let claims = makeAccessClaims(
            userID: userID,
            sessionID: sessionID,
            scope: scope,
            now: now,
            version: version,
            config: validatedConfig
        )

        let headerData = try JSONEncoder().encode([
            "alg": "HS256",
            "typ": "JWT",
            "kid": validatedConfig.signingKeyID
        ])
        let payloadData = try JSONEncoder().encode(claims)
        let signingInput = "\(base64URLEncode(headerData)).\(base64URLEncode(payloadData))"
        let signature = hmacSHA256(input: signingInput, secret: validatedConfig.signingSecret)

        return "\(signingInput).\(signature)"
    }

    static func validateAccessToken(
        _ token: String,
        now: Date = Date(),
        config: Configuration = configuration(),
        allowedClockSkewSeconds: Int = 30
    ) throws -> AccessTokenClaims {
        let validatedConfig = try validatedConfiguration(config)

        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { throw ValidationError.malformedToken }

        let signingInput = "\(parts[0]).\(parts[1])"
        guard
            let headerData = base64URLDecode(String(parts[0])),
            let header = try? JSONDecoder().decode(AccessTokenHeader.self, from: headerData)
        else {
            throw ValidationError.malformedToken
        }
        try validateHeader(header)

        let signingSecret = try resolveVerificationSecret(header: header, config: validatedConfig)
        let expectedSignature = hmacSHA256(input: signingInput, secret: signingSecret)
        guard constantTimeEquals(expectedSignature, String(parts[2])) else {
            throw ValidationError.signatureMismatch
        }

        guard let payload = base64URLDecode(String(parts[1])) else { throw ValidationError.malformedToken }
        let claims = try JSONDecoder().decode(AccessTokenClaims.self, from: payload)
        try validate(claims: claims, now: now, config: validatedConfig, allowedClockSkewSeconds: allowedClockSkewSeconds)
        return claims
    }

    static func classifyValidationFailure(_ error: any Error) -> ValidationFailureKind {
        guard let validationError = error as? ValidationError else {
            return .unknown
        }

        switch validationError {
        case .malformedToken, .missingKeyID, .unsupportedAlgorithm, .unsupportedType, .invalidKeyID, .unknownKeyID, .signatureMismatch:
            return .tokenIntegrity
        case .invalidSubject, .invalidSession, .invalidVersion, .invalidScope, .issuerMismatch, .audienceMismatch:
            return .tokenClaims
        case .expired, .notYetValid:
            return .tokenTiming
        case .invalidSigningSecret, .invalidPreviousKeyID, .invalidPreviousSigningSecret:
            return .configuration
        }
    }

    static func validationFailureCode(_ error: any Error) -> String {
        guard let validationError = error as? ValidationError else {
            return "unknown_error"
        }

        switch validationError {
        case .malformedToken:
            return "malformed_token"
        case .missingKeyID:
            return "missing_key_id"
        case .unsupportedAlgorithm:
            return "unsupported_algorithm"
        case .unsupportedType:
            return "unsupported_type"
        case .invalidKeyID:
            return "invalid_key_id"
        case .unknownKeyID:
            return "unknown_key_id"
        case .invalidSigningSecret:
            return "invalid_signing_secret"
        case .invalidPreviousKeyID:
            return "invalid_previous_key_id"
        case .invalidPreviousSigningSecret:
            return "invalid_previous_signing_secret"
        case .invalidSubject:
            return "invalid_subject"
        case .invalidSession:
            return "invalid_session"
        case .invalidVersion:
            return "invalid_version"
        case .invalidScope:
            return "invalid_scope"
        case .issuerMismatch:
            return "issuer_mismatch"
        case .audienceMismatch:
            return "audience_mismatch"
        case .expired:
            return "expired"
        case .notYetValid:
            return "not_yet_valid"
        case .signatureMismatch:
            return "signature_mismatch"
        }
    }

    static func validateConfigurationAtStartup(
        mode: StartupValidationMode,
        logger: Logger,
        config: Configuration = configuration()
    ) throws {
        guard mode != .off else { return }

        do {
            _ = try validatedConfiguration(config)
        } catch {
            let code = validationFailureCode(error)
            var metadata: Logger.Metadata = [
                "jwt_config_error_code": .string(code),
                "jwt_startup_validation_mode": .string(startupValidationModeLabel(mode))
            ]
            metadata["jwt_startup_validation_status"] = .string(mode == .fail ? "startup_blocked" : "startup_warning")
            logger.critical("JWT configuration validation failed during startup", metadata: metadata)

            if mode == .fail {
                throw error
            }
        }
    }

    private static func startupValidationModeLabel(_ mode: StartupValidationMode) -> String {
        switch mode {
        case .off:
            return "off"
        case .warn:
            return "warn"
        case .fail:
            return "fail"
        }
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
        guard UUID(uuidString: claims.sub) != nil else {
            throw ValidationError.invalidSubject
        }
        guard UUID(uuidString: claims.sid) != nil else {
            throw ValidationError.invalidSession
        }
        guard claims.ver >= 1 else {
            throw ValidationError.invalidVersion
        }
        guard isScopeValid(claims.scope) else {
            throw ValidationError.invalidScope
        }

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

    private static func resolveVerificationSecret(
        header: AccessTokenHeader,
        config: Configuration
    ) throws -> String {
        guard let kid = normalizedKeyID(header.kid) else {
            throw ValidationError.missingKeyID
        }
        guard isKeyIDValid(kid) else {
            throw ValidationError.invalidKeyID
        }

        if kid == config.signingKeyID {
            return config.signingSecret
        }

        if let previous = config.previousSecretsByKeyID[kid] {
            return previous
        }
        throw ValidationError.unknownKeyID
    }

    private static func constantTimeEquals(_ lhs: String, _ rhs: String) -> Bool {
        let lhsBytes = Array(lhs.utf8)
        let rhsBytes = Array(rhs.utf8)
        let count = max(lhsBytes.count, rhsBytes.count)
        var diff = UInt8(lhsBytes.count == rhsBytes.count ? 0 : 1)

        for index in 0..<count {
            let left = index < lhsBytes.count ? lhsBytes[index] : 0
            let right = index < rhsBytes.count ? rhsBytes[index] : 0
            diff |= left ^ right
        }

        return diff == 0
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

    private static func validateHeader(_ header: AccessTokenHeader) throws {
        let alg = header.alg?.trimmingCharacters(in: .whitespacesAndNewlines)
        let typ = header.typ?.trimmingCharacters(in: .whitespacesAndNewlines)

        guard alg == "HS256" else {
            throw ValidationError.unsupportedAlgorithm
        }
        guard typ == "JWT" else {
            throw ValidationError.unsupportedType
        }

        guard let kid = normalizedKeyID(header.kid) else {
            throw ValidationError.missingKeyID
        }
        if isKeyIDValid(kid) == false {
            throw ValidationError.invalidKeyID
        }
    }

    private static func isScopeValid(_ scope: [String]) -> Bool {
        guard scope.isEmpty == false else {
            return true
        }

        for rawScope in scope {
            let normalized = rawScope.trimmingCharacters(in: .whitespacesAndNewlines)
            guard normalized.isEmpty == false else {
                return false
            }
            guard normalized.count <= 128 else {
                return false
            }
        }
        return true
    }

    private static func normalizedKeyID(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
    }

    private static func isKeyIDValid(_ kid: String) -> Bool {
        guard kid.count <= 128 else { return false }
        return kid.unicodeScalars.allSatisfy { scalar in
            switch scalar {
            case "A"..."Z", "a"..."z", "0"..."9", "-", "_", ".":
                return true
            default:
                return false
            }
        }
    }

    private static func validatedConfiguration(_ config: Configuration) throws -> Configuration {
        let activeSecret = config.signingSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard activeSecret.isEmpty == false else {
            throw ValidationError.invalidSigningSecret
        }
        let activeKeyID = config.signingKeyID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard activeKeyID.isEmpty == false, isKeyIDValid(activeKeyID) else {
            throw ValidationError.invalidKeyID
        }

        var normalizedPrevious: [String: String] = [:]
        for (rawKeyID, rawSecret) in config.previousSecretsByKeyID {
            let keyID = rawKeyID.trimmingCharacters(in: .whitespacesAndNewlines)
            guard keyID.isEmpty == false, isKeyIDValid(keyID) else {
                throw ValidationError.invalidPreviousKeyID
            }
            let secret = rawSecret.trimmingCharacters(in: .whitespacesAndNewlines)
            guard secret.isEmpty == false else {
                throw ValidationError.invalidPreviousSigningSecret
            }
            if keyID == activeKeyID {
                continue
            }
            normalizedPrevious[keyID] = secret
        }

        return Configuration(
            issuer: config.issuer,
            audience: config.audience,
            accessTokenTTLSeconds: config.accessTokenTTLSeconds,
            signingSecret: activeSecret,
            signingKeyID: activeKeyID,
            previousSecretsByKeyID: normalizedPrevious
        )
    }

    private struct AccessTokenHeader: Codable {
        let alg: String?
        let typ: String?
        let kid: String?
    }
}
