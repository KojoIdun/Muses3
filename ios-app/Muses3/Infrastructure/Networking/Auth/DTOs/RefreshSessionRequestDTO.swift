import Foundation

/// Request body for POST /auth/refresh.
struct RefreshSessionRequestDTO: Encodable, Sendable {
    let refreshToken: String
}
