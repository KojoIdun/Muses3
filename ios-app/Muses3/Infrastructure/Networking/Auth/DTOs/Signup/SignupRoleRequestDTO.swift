import Foundation // Needed for UUID because role submission is draft-bound.

/// Request payload for attaching a selected role to an existing signup draft.
struct SignupRoleRequestDTO: Codable, Sendable { // Codable enables JSON encoding and Sendable keeps concurrency usage explicit.

    /// Signup draft being updated.
    let draftId: UUID // Required because mid-signup writes are draft-scoped.

    /// Selected role name as backend-compatible value.
    let role: String // Non-empty role value sanitized by interactor/client before transport.
}
