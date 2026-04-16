import Foundation

struct SignupGuidelinesAcceptResponseDTO: Codable, Sendable {
    let draftId: UUID
    let userId: UUID
    let hasAcceptedTCPP: Bool
    let guidelinesVersionAccepted: String
    let acceptedAt: Date
    let nextStep: String
    let accessToken: String?
    let accessTokenExpiresAt: Date?
    let refreshToken: String?
    let refreshTokenExpiresAt: Date?
}
