import Foundation
import Vapor

struct SignupInterestsResponseDTO: Content, Sendable {
    let draftId: UUID
    let interests: [String]
    let nextStep: String
}
