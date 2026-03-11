import Foundation // Needed for UUID because the request must identify which signup draft is being updated.
import Vapor // Needed for Content so Vapor can decode the JSON payload into this DTO.

/// Request payload for attaching a display name to an existing signup draft.
///
/// This endpoint is draft-bound:
/// - the client must identify which signup draft is progressing
/// - the display name belongs to the in-progress draft, not a completed user yet
/// - the server remains the final authority for sanitization and validation
struct SignupDisplayNameRequestDTO: Content, Sendable { // Content is required for Vapor request decoding and Sendable keeps concurrency usage explicit.

    /// Identifies the signup draft that is currently on the display-name step.
    let draftId: UUID // Draft identity is required because signup progression is draft-scoped on the backend.

    /// Raw display name entered by the user.
    ///
    /// This value is untrusted boundary input and must be sanitized server-side.
    let displayName: String // Raw visible display name submitted from the display-name signup screen.
}