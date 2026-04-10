import Foundation
import Vapor
import Crypto

/// Utility for generating and verifying refresh-token material.
///
/// This is intentionally separate from controllers/services so token
/// construction and hashing rules can be migrated without touching route code.
enum TokenGenerator {
    /// Session token entropy for legacy session rows.
    private static let sessionTokenEntropyBytes = 32

    /// Number of random bytes used to build refresh-token entropy.
    /// 32 bytes = 256 bits.
    private static let refreshTokenEntropyBytes = 32

    /// Prefix allows format/version migration while preserving backward compatibility.
    private static let refreshTokenPrefix = "rt_v1"
    /// 32-byte entropy encoded as unpadded base64url is always 43 characters.
    private static let refreshTokenBodyExactLength = 43
    /// Defensive cap to avoid pathological token-size parsing attempts.
    /// Canonical token is 49 chars (`rt_v1.` + 43-char body); this leaves room for future minor growth.
    private static let refreshTokenRawMaxLength = 128

    /// Legacy session token issuance used by current session table.
    /// Kept for backward compatibility while refresh-family migration is additive.
    static func makeSessionToken() throws -> String {
        var bytes = [UInt8](repeating: 0, count: sessionTokenEntropyBytes)
        var generator = SystemRandomNumberGenerator()
        for index in bytes.indices {
            bytes[index] = UInt8.random(in: UInt8.min...UInt8.max, using: &generator)
        }
        return Data(bytes).base64EncodedString()
    }

    /// Default session expiry for existing session rows.
    /// This intentionally preserves pre-refresh-family behavior.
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
        let normalized = normalizeRefreshTokenRaw(refreshToken)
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
        let normalized = normalizeRefreshTokenRaw(refreshToken)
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
        let normalized = normalizeRefreshTokenRaw(raw)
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

    private static func normalizeRefreshTokenRaw(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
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

struct RefreshTokenPair: Sendable {
    let plaintextToken: String
    let hashedToken: String
}

struct ParsedRefreshToken: Sendable, Equatable {
    let version: String
    let body: String
    let raw: String
}
