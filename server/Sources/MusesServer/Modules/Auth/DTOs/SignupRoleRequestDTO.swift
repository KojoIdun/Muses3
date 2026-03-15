import Foundation // Needed for UUID because role submission is draft-bound.
import Vapor // Needed for Content so Vapor can decode request JSON into this DTO.

/// Request payload for attaching a selected role to an existing signup draft.
struct SignupRoleRequestDTO: Content, Sendable {

    /// Signup draft being updated.
    let draftId: UUID

    /// Selected role in backend-compatible slug form.
    let role: String
}
