import Foundation // Needed for UUID and Date metadata.

struct AuditEvent: Codable, Sendable {
    let id: UUID
    let action: String
    let occurredAt: Date
    let actorID: UUID?
    let targetID: UUID?
    let metadata: [String: String]
}
