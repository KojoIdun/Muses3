import Vapor // Needed so Vapor can encode this DTO into JSON responses sent back to the iOS client.
import Foundation // Needed for UUID which identifies the authenticated or pending-verification user.

/// Response DTO for authentication-related flows.
///
/// This DTO is intentionally reused for:
/// - /auth/login
/// - /auth/verify
///
/// It must be expressive enough for the client to know:
/// - whether login is fully complete
/// - whether verification is still required
/// - which verification channel is required
struct LoginResponseDTO: Content, Sendable { // Content allows Vapor JSON encoding, Sendable keeps cross-concurrency usage explicit.

    /// The authenticated or pending-verification user's identifier.
    ///
    /// The iOS app converts this into its strong `UserID` domain type.
    let userId: UUID

    /// Opaque session token.
    ///
    /// This is:
    /// - nil when verification is still required
    /// - non-nil when login or verification completed successfully
    let token: String?

    /// Authoritative server expiration for the issued session token.
    ///
    /// This is nil whenever login is not yet complete and no session exists.
    let expiresAt: Date?

    /// Tells the client whether the user must still complete a verification step.
    ///
    /// When true:
    /// - token will be nil
    /// - verificationType must describe which screen to route to
    let verificationRequired: Bool

    /// Describes which verification channel the client must present next.
    ///
    /// Expected values for now:
    /// - "email"
    /// - "phone"
    ///
    /// This is nil when:
    /// - login is already complete
    /// - verification has already succeeded
    let verificationType: String?

    /// Authoritative OTP expiration for an auto-started verification challenge.
    let verificationExpiresAt: Date?

    /// Authoritative resend availability for an auto-started verification challenge.
    let verificationResendAvailableAt: Date?

    let availableVerificationTypes: [String]?
}