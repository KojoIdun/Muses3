import Foundation

struct SignupInterestsResponseDTO: Codable, Sendable {
    let draftId: UUID
    let interests: [String]
    let nextStep: String
}
