import Foundation

/// Response payload for POST /auth/refresh.
struct RefreshSessionResponseDTO: Decodable, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date
    /// Rotated refresh token — must replace the stored token immediately.
    let refreshToken: String
    let refreshTokenExpiresAt: Date
    let tokenType: String
}
