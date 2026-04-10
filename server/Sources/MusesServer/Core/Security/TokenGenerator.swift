import Foundation
import Vapor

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
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else {
            throw Abort(.badRequest, reason: "Refresh token is required")
        }

        return try Bcrypt.hash(normalized)
    }

    /// Verifies a plaintext token against stored hash.
    static func verifyRefreshToken(_ refreshToken: String, matches hash: String) throws -> Bool {
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else { return false }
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
}

struct RefreshTokenPair: Sendable {
    let plaintextToken: String
    let hashedToken: String
}
