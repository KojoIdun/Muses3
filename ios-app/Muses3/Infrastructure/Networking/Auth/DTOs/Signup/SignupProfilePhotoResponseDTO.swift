import Foundation

/// Response payload for signup profile-photo step.
struct SignupProfilePhotoResponseDTO: Codable, Sendable {
    let draftId: UUID
    let profilePhotoUploadKey: String?
    let hasProfilePhoto: Bool
    let nextStep: String
}
