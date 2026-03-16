import Foundation // Needed for UUID because profile-photo submission is draft-bound.
import Vapor // Needed for Content so Vapor can decode this request payload.

/// Request payload for the signup profile-photo step.
///
/// This endpoint supports both:
/// - explicit skip (`not now`)
/// - continue with uploaded profile photo metadata
struct SignupProfilePhotoRequestDTO: Content, Sendable {

    /// Signup draft being updated.
    let draftId: UUID

    /// True when the user has explicitly selected and uploaded a profile photo.
    ///
    /// Product behavior:
    /// - false => this is a skip/not-now submission
    /// - true  => continue flow only if an upload key is provided
    let hasProfilePhoto: Bool

    /// Optional temporary media/upload key for the selected profile photo.
    ///
    /// This can remain nil on skip submissions.
    let profilePhotoUploadKey: String?
}
