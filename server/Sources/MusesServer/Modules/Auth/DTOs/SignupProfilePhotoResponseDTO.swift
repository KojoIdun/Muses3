import Foundation // Needed for UUID in profile-photo response payload.
import Vapor // Needed for Content so Vapor can encode JSON response body.

/// Response payload for successful signup profile-photo step submission.
struct SignupProfilePhotoResponseDTO: Content, Sendable {

    /// Signup draft updated by this request.
    let draftId: UUID

    /// Authoritative persisted key (or nil when skipped).
    let profilePhotoUploadKey: String?

    /// Whether the server recorded a profile photo for this draft.
    let hasProfilePhoto: Bool

    /// Server-authoritative next step.
    let nextStep: String
}
