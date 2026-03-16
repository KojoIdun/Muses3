import Foundation

/// Request payload for signup profile-photo step.
struct SignupProfilePhotoRequestDTO: Codable, Sendable {
    let draftId: UUID
    let hasProfilePhoto: Bool
    let profilePhotoUploadKey: String?
}
