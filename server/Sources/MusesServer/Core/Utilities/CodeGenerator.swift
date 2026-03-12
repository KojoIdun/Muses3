import Foundation // Needed for string formatting and Date
import Vapor // Provides secure random bytes utilities if needed later

/// Generates short verification codes (OTP).
/// These are stored in `verification_codes` with a `type` and `expires_at`.
enum CodeGenerator { // Namespace to keep generation policy consistent

    /// Generates a numeric code with a fixed number of digits (default 6).
    static func makeNumericCode(digits: Int = AuthPolicy.Verification.codeLength) throws -> String { // Throws when misconfigured
        guard digits >= 4 && digits <= 10 else { // Prevent silly/insecure configurations
            throw Abort(.internalServerError, reason: "Invalid verification code length.") // Developer error
        }

        // We generate an integer in [0, 10^digits) and left-pad with zeros.
        // This ensures codes like "000123" are possible and valid.
        let upperBound = Int(pow(10.0, Double(digits))) // Computes 10^digits
        let value = Int.random(in: 0..<upperBound) // Random numeric value
        let formatted = String(format: "%0*u", digits, value) // Left-pad with zeros to fixed width

        return formatted // This is the OTP code saved to DB and delivered via SMS/email provider
    }

    /// Standard expiry policy for verification codes.
    static func defaultExpiry(from now: Date = Date()) -> Date { // Keeps expiry consistent everywhere
        return now.addingTimeInterval(60 * 10) // 10 minutes; common OTP TTL
    }
}
