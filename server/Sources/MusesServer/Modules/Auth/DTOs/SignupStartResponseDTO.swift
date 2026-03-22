import Foundation // Needed for UUID used as the authoritative signup draft identifier.
import Vapor // Needed so Vapor can encode this DTO into JSON responses sent back to the iOS client.

/// Response DTO for starting a signup draft.
///
/// This tells the client:
/// - which draft was created
/// - what resumable token belongs to that draft
/// - what verification channel should continue next
/// - which next step the signup flow should show
struct SignupStartResponseDTO: Content, Sendable {

    /// Authoritative signup draft identifier.
    ///
    /// The client should keep this so future draft update,
    /// verification, and completion requests can target the same draft.
    let draftId: UUID

    /// Opaque resumable signup draft token.
    ///
    /// This is used to safely resume or continue draft-bound signup work.
    let draftToken: String

    /// Verification method selected for this draft.
    ///
    /// Expected values for now:
    /// - "email"
    /// - "phone"
    let verificationMethod: String

    /// Next client step after draft creation.
    ///
    /// For the current flow this will usually be something like:
    /// - "verify_identifier"
    let nextStep: String

    // Server-authoritative draft expiration timestamp.
    let expiresAt: Date

    // Server-authoritative OTP expiration timestamp for the initial draft verification challenge.
    let verificationExpiresAt: Date

    // Server-authoritative resend cooldown completion timestamp for the initial draft verification challenge.
    let resendAvailableAt: Date
}