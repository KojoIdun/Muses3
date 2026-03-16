import Foundation // Needed for UUID because guidelines acceptance is draft-bound.
import Vapor // Needed for Content so Vapor can decode request JSON.

/// Request payload for final signup guidelines/legal acceptance.
struct SignupGuidelinesAcceptRequestDTO: Content, Sendable {

    /// Signup draft being finalized.
    let draftId: UUID

    /// Required legal checkbox acknowledgment from client UI.
    ///
    /// This is the explicit acceptance of:
    /// - terms and conditions
    /// - privacy policy
    let hasAcceptedTCPP: Bool

    /// Version string for community guidelines/legal copy accepted.
    ///
    /// Default client behavior may send a stable value like `v1`.
    let guidelinesVersion: String
}
