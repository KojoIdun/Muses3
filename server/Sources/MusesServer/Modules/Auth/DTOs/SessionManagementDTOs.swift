import Foundation
import Vapor

struct SessionListItemDTO: Content, Sendable {
    let sessionID: UUID
    let expiresAt: Date
    let createdAt: Date?
    let lastSeenAt: Date?
    let deviceName: String?
    let clientPlatform: String?
    let clientVersion: String?
    let revokedAt: Date?
    let revokedReason: String?
}

struct ListSessionsResponseDTO: Content, Sendable {
    let sessions: [SessionListItemDTO]
    let activeCount: Int
    let revokedCount: Int
}

struct RevokeSessionRequestDTO: Content, Sendable {
    let sessionID: UUID
    let reason: String?
}

struct RevokeSessionResponseDTO: Content, Sendable {
    let sessionID: UUID
    let revoked: Bool
    let reason: String
}

struct RevokeOtherSessionsResponseDTO: Content, Sendable {
    let revokedCount: Int
    let keptCurrentSession: Bool
    let reason: String
}


struct RefreshSessionRequestDTO: Content, Sendable {
    let refreshToken: String
}

struct RefreshSessionResponseDTO: Content, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date
    let refreshToken: String
    let refreshTokenExpiresAt: Date
    let tokenType: String

    init(
        accessToken: String,
        accessTokenExpiresAt: Date,
        refreshToken: String,
        refreshTokenExpiresAt: Date,
        tokenType: String = "Bearer"
    ) {
        self.accessToken = accessToken
        self.accessTokenExpiresAt = accessTokenExpiresAt
        self.refreshToken = refreshToken
        self.refreshTokenExpiresAt = refreshTokenExpiresAt
        self.tokenType = tokenType
    }
}

struct LogoutResponseDTO: Content, Sendable {
    let loggedOut: Bool
    let reason: String
}
