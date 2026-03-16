import Foundation

/// Response payload for signup guidelines acceptance/finalization.
struct SignupGuidelinesAcceptResponseDTO: Codable, Sendable {
    let draftId: UUID
    let userId: UUID
    let hasAcceptedTCPP: Bool
    let guidelinesVersionAccepted: String
    let acceptedAt: Date
    let nextStep: String
}
