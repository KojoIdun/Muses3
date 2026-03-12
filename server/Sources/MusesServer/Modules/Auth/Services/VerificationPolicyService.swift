import Foundation // Needed for Locale normalization and TimeInterval values used by shared verification policy.
import Vapor // Needed for Abort so policy validation can fail with explicit HTTP-safe errors.

/// Centralized policy for verification-channel rules and reusable verification timing limits.
///
/// This service intentionally stays small for now.
/// It exists to remove duplicated policy values from VerificationService
/// without prematurely splitting the whole verification lifecycle.
struct VerificationPolicyService { // Stateless namespace-style service is appropriate because these are pure shared policy helpers.

    // MARK: - Supported Channels

    /// Canonical email verification channel value.
    static let emailType = "email" // Shared constant prevents channel-string drift across verification flows.

    /// Canonical phone verification channel value.
    static let phoneType = "phone" // Shared constant prevents channel-string drift across verification flows.

    // MARK: - Shared Limits

    /// Shared resend cooldown for verification challenges.
    static let resendCooldown: TimeInterval = AuthPolicy.Verification.resendCooldown // Current verification flows all use a 30-second cooldown and should stay aligned.

    /// Shared maximum allowed failed verification attempts before a fresh code is required.
    static let maxAttempts = AuthPolicy.Verification.maxAttempts // Current verification flows all use a 5-attempt ceiling and should stay aligned.

    // MARK: - Channel Helpers

    /// Normalizes a raw verification channel value into its canonical representation.
    static func normalizeVerificationType(_ rawValue: String) -> String { // Pure normalization helper keeps channel handling deterministic across the service layer.
        rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so copied or malformed values behave predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so comparisons remain deterministic.
    }

    /// Returns true when the normalized value is one of the currently supported verification channels.
    static func isSupportedVerificationType(_ normalizedValue: String) -> Bool { // Shared boolean helper prevents duplicated two-channel checks throughout verification flows.
        normalizedValue == emailType || normalizedValue == phoneType // Only email and phone are currently supported verification channels.
    }

    /// Normalizes and validates a raw verification channel value, throwing if unsupported.
    static func requireSupportedVerificationType(_ rawValue: String) throws -> String { // Shared throwing helper keeps boundary validation and normalization in one place.
        let normalizedValue = normalizeVerificationType(rawValue) // Normalize first so validation works against canonical values.

        guard isSupportedVerificationType(normalizedValue) else { // Reject anything outside the currently supported verification channel set.
            throw Abort(.badRequest, reason: "Invalid verification type.") // User-safe boundary failure keeps malformed requests explicit.
        }

        return normalizedValue // Return the canonical supported channel value for downstream logic.
    }
}
