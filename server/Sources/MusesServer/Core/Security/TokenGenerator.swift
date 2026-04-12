import Foundation
import Vapor
import Crypto

/// Utility for generating and verifying refresh-token material.
///
/// This is intentionally separate from controllers/services so token
/// construction and hashing rules can be migrated without touching route code.
enum TokenGenerator {
    /// Internal session-handle entropy for `sessions.token` row identity.
    /// This value is never returned as a bearer credential.
    private static let sessionHandleEntropyBytes = 32
    /// Prefix scopes session-handle format/version for future migrations.
    private static let sessionHandlePrefix = "ssh_v1"
    /// 32-byte entropy encoded as unpadded base64url is always 43 characters.
    private static let sessionHandleBodyExactLength = 43
    /// Defensive cap to avoid pathological session-handle parsing attempts.
    private static let sessionHandleRawMaxLength = 128
    /// Absolute hard cap applied before normalization to avoid expensive processing on adversarial session-handle input.
    private static let sessionHandleInputHardLimit = 4096

    /// Number of random bytes used to build refresh-token entropy.
    /// 32 bytes = 256 bits.
    private static let refreshTokenEntropyBytes = 32

    /// Prefix scopes refresh token format/version.
    private static let refreshTokenPrefix = "rt_v1"
    /// 32-byte entropy encoded as unpadded base64url is always 43 characters.
    private static let refreshTokenBodyExactLength = 43
    /// Defensive cap to avoid pathological token-size parsing attempts.
    /// Canonical token is 49 chars (`rt_v1.` + 43-char body); this leaves room for future minor growth.
    private static let refreshTokenRawMaxLength = 128
    /// Absolute hard cap applied before normalization to prevent expensive processing on adversarial input.
    private static let refreshTokenInputHardLimit = 4096

    /// Issues an internal session row handle for `sessions.token`.
    ///
    /// This handle is only used for durable row identity + uniqueness;
    /// client-facing bearer auth is JWT access + refresh-family only.
    /// Format: `ssh_v1.<base64url(random_32_bytes)>`
    static func issueSessionHandle() -> String {
        var bytes = [UInt8](repeating: 0, count: sessionHandleEntropyBytes)
        var generator = SystemRandomNumberGenerator()
        for index in bytes.indices {
            bytes[index] = UInt8.random(in: UInt8.min...UInt8.max, using: &generator)
        }

        let body = encodeBase64URL(Data(bytes))
        return "\(sessionHandlePrefix).\(body)"
    }

    /// Parses and validates a session handle.
    static func parseSessionHandle(_ raw: String) -> ParsedSessionHandle? {
        guard let normalized = normalizeSessionHandleRaw(raw) else { return nil }
        guard normalized.isEmpty == false else { return nil }
        guard normalized.utf8.count <= sessionHandleRawMaxLength else { return nil }

        let components = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count == 2 else { return nil }
        guard String(components[0]) == sessionHandlePrefix else { return nil }

        let body = String(components[1])
        guard body.count == sessionHandleBodyExactLength else { return nil }
        guard body.unicodeScalars.allSatisfy(isBase64URLScalar) else { return nil }
        guard let decoded = decodeBase64URL(body), decoded.count == sessionHandleEntropyBytes else { return nil }
        guard encodeBase64URL(decoded) == body else { return nil }

        return ParsedSessionHandle(version: sessionHandlePrefix, body: body, raw: normalized)
    }

    /// Default session expiry for session rows.
    static func defaultExpiry() -> Date {
        Date().addingTimeInterval(60 * 60 * 24 * 30)
    }

    /// Creates a random, opaque refresh token string safe for transport/storage.
    ///
    /// Format: `rt_v1.<base64url(random_32_bytes)>`
    static func issueRefreshToken() -> String {
        var bytes = [UInt8](repeating: 0, count: refreshTokenEntropyBytes)
        var generator = SystemRandomNumberGenerator()
        for index in bytes.indices {
            bytes[index] = UInt8.random(in: UInt8.min...UInt8.max, using: &generator)
        }

        let tokenBody = Data(bytes)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        return "\(refreshTokenPrefix).\(tokenBody)"
    }

    /// Hashes a refresh token for database storage.
    ///
    /// We never store raw refresh tokens in persistent storage.
    static func hashRefreshToken(_ refreshToken: String) throws -> String {
        guard let normalized = normalizeRefreshTokenRaw(refreshToken) else {
            throw Abort(.badRequest, reason: "Refresh token format is invalid")
        }
        guard normalized.isEmpty == false else {
            throw Abort(.badRequest, reason: "Refresh token is required")
        }
        guard parseRefreshToken(normalized) != nil else {
            throw Abort(.badRequest, reason: "Refresh token format is invalid")
        }

        return try Bcrypt.hash(normalized)
    }

    /// Verifies a plaintext token against stored hash.
    static func verifyRefreshToken(_ refreshToken: String, matches hash: String) throws -> Bool {
        guard let normalized = normalizeRefreshTokenRaw(refreshToken) else { return false }
        guard normalized.isEmpty == false else { return false }
        guard parseRefreshToken(normalized) != nil else { return false }
        return try Bcrypt.verify(normalized, created: hash)
    }

    /// Creates a refresh token pair used by rotate/login issuance flows.
    ///
    /// Returns both plaintext token (client response) and hashed token
    /// (storage value) to ensure storage never persists raw token material.
    static func issueHashedRefreshTokenPair() throws -> RefreshTokenPair {
        let plaintextToken = issueRefreshToken()
        let hashedToken = try hashRefreshToken(plaintextToken)
        return RefreshTokenPair(plaintextToken: plaintextToken, hashedToken: hashedToken)
    }

    static func lookupHash(forRefreshToken raw: String) -> String? {
        guard let parsed = parseRefreshToken(raw) else { return nil }
        let digest = SHA256.hash(data: Data(parsed.raw.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func parseRefreshToken(_ raw: String) -> ParsedRefreshToken? {
        guard let normalized = normalizeRefreshTokenRaw(raw) else { return nil }
        guard normalized.isEmpty == false else { return nil }
        guard normalized.utf8.count <= refreshTokenRawMaxLength else { return nil }

        let components = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count == 2 else { return nil }
        guard String(components[0]) == refreshTokenPrefix else { return nil }

        let body = String(components[1])
        guard body.count == refreshTokenBodyExactLength else { return nil }
        guard body.unicodeScalars.allSatisfy(isBase64URLScalar) else { return nil }
        guard let decoded = decodeBase64URL(body), decoded.count == refreshTokenEntropyBytes else { return nil }
        guard encodeBase64URL(decoded) == body else { return nil }

        return ParsedRefreshToken(version: refreshTokenPrefix, body: body, raw: normalized)
    }

    private static func isBase64URLScalar(_ scalar: UnicodeScalar) -> Bool {
        switch scalar {
        case "A"..."Z", "a"..."z", "0"..."9", "-", "_":
            return true
        default:
            return false
        }
    }

    private static func decodeBase64URL(_ encoded: String) -> Data? {
        var candidate = encoded
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = candidate.count % 4
        if remainder > 0 {
            candidate.append(String(repeating: "=", count: 4 - remainder))
        }
        return Data(base64Encoded: candidate)
    }

    private static func encodeBase64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func normalizeRefreshTokenRaw(_ raw: String) -> String? {
        guard raw.utf8.count <= refreshTokenInputHardLimit else { return nil }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizeSessionHandleRaw(_ raw: String) -> String? {
        guard raw.utf8.count <= sessionHandleInputHardLimit else { return nil }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct RefreshTokenPair: Sendable {
    let plaintextToken: String
    let hashedToken: String
}

struct ParsedRefreshToken: Sendable, Equatable {
    let version: String
    let body: String
    let raw: String
}

struct ParsedSessionHandle: Sendable, Equatable {
    let version: String
    let body: String
    let raw: String
}
