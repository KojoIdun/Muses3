import Foundation

struct SignupInterestsRequestDTO: Codable, Sendable {
    let draftId: UUID
    let interests: [String]
}
