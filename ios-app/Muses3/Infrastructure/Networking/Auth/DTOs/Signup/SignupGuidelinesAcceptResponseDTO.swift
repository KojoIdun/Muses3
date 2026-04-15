import Foundation

/// Response payload for signup guidelines acceptance/finalization.
struct SignupGuidelinesAcceptResponseDTO: Codable, Sendable {
    let draftId: UUID
    let userId: UUID
    let hasAcceptedTCPP: Bool
    let guidelinesVersionAccepted: String
    let acceptedAt: Date
    let nextStep: String
    /// Issued access token for immediately starting an authenticated session after signup.
    let accessToken: String?
    /// Expiry timestamp for the issued access token.
    let accessTokenExpiresAt: Date?
    /// Issued refresh token for silent access-token rotation after signup.
    let refreshToken: String?
    /// Expiry timestamp for the issued refresh token.
    let refreshTokenExpiresAt: Date?
}
