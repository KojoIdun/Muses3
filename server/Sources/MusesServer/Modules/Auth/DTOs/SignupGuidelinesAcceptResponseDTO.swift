import Foundation // Needed for UUID and Date used in this completion response payload.
import Vapor // Needed for Content so Vapor can encode response JSON.

/// Response payload for successful guidelines acceptance + draft finalization.
struct SignupGuidelinesAcceptResponseDTO: Content, Sendable {

    /// Finalized signup draft identity.
    let draftId: UUID

    /// Created committed user identity.
    let userId: UUID

    /// Persisted legal acceptance value.
    let hasAcceptedTCPP: Bool

    /// Persisted guidelines version accepted.
    let guidelinesVersionAccepted: String

    /// Persisted acceptance timestamp.
    let acceptedAt: Date

    /// Completion marker for client routing.
    let nextStep: String

    /// Issued access token so the client can start an authenticated session immediately after signup.
    let accessToken: String

    /// Expiry timestamp for the issued access token.
    let accessTokenExpiresAt: Date

    /// Issued refresh token so the client can rotate the access token without re-authentication.
    let refreshToken: String

    /// Expiry timestamp for the issued refresh token.
    let refreshTokenExpiresAt: Date
}
