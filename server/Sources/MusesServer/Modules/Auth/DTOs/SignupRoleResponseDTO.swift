import Foundation // Needed for UUID used in role step response payload.
import Vapor // Needed for Content so Vapor can encode this DTO as JSON.

/// Response payload for successful signup role-step submission.
struct SignupRoleResponseDTO: Content, Sendable {

    /// Signup draft that was updated.
    let draftId: UUID

    /// Server-accepted role value.
    let role: String

    /// Next signup step from server-authoritative progression.
    let nextStep: String
}
