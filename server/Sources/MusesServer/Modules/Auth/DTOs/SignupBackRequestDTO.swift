import Foundation
import Vapor

/// Request payload for rolling a signup draft backward by one server-authoritative step.
struct SignupBackRequestDTO: Content, Sendable {
    let draftId: UUID
}
