import Foundation

struct RefreshSessionResponseDTO: Decodable, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date
    let refreshToken: String
    let refreshTokenExpiresAt: Date
    let tokenType: String
}
