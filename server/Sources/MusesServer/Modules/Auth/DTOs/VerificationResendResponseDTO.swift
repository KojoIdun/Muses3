import Foundation // Needed for Date timestamps returned to the client.
import Vapor // Needed for Content conformance so Vapor can encode this DTO as JSON.

/// Response DTO returned after resending an existing-user verification code.
///
/// The client uses these authoritative timestamps to drive OTP expiry and resend
/// cooldown UI instead of guessing locally.
struct VerificationResendResponseDTO: Content, Sendable {
    let channel: String
    let expiresAt: Date
    let resendAvailableAt: Date
}
