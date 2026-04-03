import Foundation
import Vapor

struct SessionListItemDTO: Content, Sendable {
    let sessionID: UUID
    let expiresAt: Date
    let createdAt: Date?
    let lastSeenAt: Date?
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
