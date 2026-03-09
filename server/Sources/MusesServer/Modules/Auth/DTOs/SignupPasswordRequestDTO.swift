import Foundation
import Vapor

/// Request payload for the signup password step.
///
/// This endpoint attaches a password to an already verified signup draft.
struct SignupPasswordRequestDTO: Content, Sendable {

    /// Draft progressing through signup.
    let draftId: UUID

    /// Raw user-entered password.
    /// Must be validated and hashed server-side.
    let password: String

}