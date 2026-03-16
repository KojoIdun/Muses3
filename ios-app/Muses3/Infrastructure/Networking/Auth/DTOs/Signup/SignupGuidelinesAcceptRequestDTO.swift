import Foundation

/// Request payload for signup guidelines acceptance/finalization.
struct SignupGuidelinesAcceptRequestDTO: Codable, Sendable {
    let draftId: UUID
    let hasAcceptedTCPP: Bool
    let guidelinesVersion: String
}
