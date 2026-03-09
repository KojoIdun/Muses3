import Foundation // Needed for UUID and String used in the request boundary payload.
import Vapor // Needed for Content so Vapor can decode JSON into this DTO.

/// Request payload for checking and tentatively reserving a username during signup.
///
/// This endpoint is draft-bound:
/// - the client must identify which signup draft is progressing
/// - the username is checked in the context of that draft
/// - a temporary reservation is created on success
struct SignupUsernameCheckRequestDTO: Content, Sendable {

    /// Identifies the signup draft that is progressing to the username step.
    let draftId: UUID

    /// Raw username entered by the user.
    ///
    /// This value is untrusted boundary input and must be sanitized server-side.
    let username: String
}