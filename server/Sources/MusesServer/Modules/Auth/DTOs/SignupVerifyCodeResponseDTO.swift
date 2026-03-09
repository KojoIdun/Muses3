import Foundation
import Vapor

struct SignupVerifyCodeResponseDTO: Content, Sendable {
    let draftId: UUID
    let identifierVerified: Bool
    let nextStep: String
}