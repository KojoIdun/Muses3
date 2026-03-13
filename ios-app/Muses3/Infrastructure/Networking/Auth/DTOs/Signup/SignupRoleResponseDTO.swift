import Foundation // Needed for UUID echoed by backend for draft continuity.

/// Response payload returned after successful signup role-step submission.
struct SignupRoleResponseDTO: Codable, Sendable { // Codable enables JSON decoding and Sendable keeps concurrency usage explicit.

    /// Signup draft that was updated.
    let draftId: UUID // Echoes authoritative draft identity for client continuity.

    /// Server-accepted role value.
    let role: String // Returned so client state mirrors persisted server truth.

    /// Backend-authoritative next step.
    let nextStep: String // Client routing should map this value rather than guessing.
}
