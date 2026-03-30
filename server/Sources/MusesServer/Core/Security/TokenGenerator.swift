import Foundation // Needed for Data and Date
import Vapor // Provides `ByteBuffer` utilities and secure random bytes via `Application.random`

/// Generates secure random tokens for sessions.
/// We store tokens in the `sessions` table and return them to the client.
enum TokenGenerator { // Namespace style to avoid accidental state

    /// Generates a URL-safe token string.
    /// - Parameter byteCount: Amount of randomness. 32 bytes is strong for auth tokens.
    static func makeSessionToken(byteCount: Int = 32) throws -> String { // Throws if randomness generation fails
        guard byteCount >= 16 else { // Enforce a security minimum to prevent weak tokens
            throw Abort(.internalServerError, reason: "Token byteCount too small.") // Developer misconfiguration
        }

        // Generate cryptographically secure random bytes.
        // Vapor's RNG is designed for secure randomness.
        let bytes = [UInt8].random(count: byteCount) // Produces `byteCount` random bytes

        // Convert to Base64URL (safe for HTTP headers and JSON without escaping issues).
        // We implement Base64URL by converting base64 then swapping characters.
        let data = Data(bytes) // Wrap bytes for Base64 encoding
        var token = data.base64EncodedString() // Standard base64 can contain + / =
        token = token.replacingOccurrences(of: "+", with: "-") // URL-safe replacement
        token = token.replacingOccurrences(of: "/", with: "_") // URL-safe replacement
        token = token.replacingOccurrences(of: "=", with: "") // Remove padding to shorten and simplify token

        return token // This is what we store as `sessions.token` and return to the iOS app
    }

    /// Standard session expiration policy.
    /// You can change this later without changing DB schema.
    static func defaultExpiry(from now: Date = Date()) -> Date { // Deterministic default makes logic consistent across endpoints
        return now.addingTimeInterval(60 * 60 * 24) // 24 hours of inactivity requires a fresh login + verification challenge.
    }
}
