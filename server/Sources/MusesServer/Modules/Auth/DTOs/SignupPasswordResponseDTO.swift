import Foundation
import Vapor

/// Response returned after the password step succeeds.
struct SignupPasswordResponseDTO: Content, Sendable {

    /// Draft continuing through signup.
    let draftId: UUID

    /// Next screen the client should present.
    let nextStep: String
}