import Foundation
import Vapor

/// Response payload for signup draft backward navigation.
struct SignupBackResponseDTO: Content, Sendable {
    let draftId: UUID
    let currentStep: String
    let expiresAt: Date
}
