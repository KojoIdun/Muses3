import Vapor

struct RevokeSessionsResponseDTO: Content, Sendable {
    let revokedCount: Int
    let reason: String
}
