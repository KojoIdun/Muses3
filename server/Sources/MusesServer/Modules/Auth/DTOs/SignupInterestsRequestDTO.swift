import Foundation
import Vapor

struct SignupInterestsRequestDTO: Content, Sendable {
    let draftId: UUID
    let interests: [String]
}
