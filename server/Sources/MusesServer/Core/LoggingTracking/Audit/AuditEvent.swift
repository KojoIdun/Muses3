import Foundation // Needed for UUID and Date metadata.

struct AuditPayload: Codable, Sendable, Equatable {
    let values: [String: String]

    init(_ values: [String: String]) {
        self.values = values
    }
}

struct AuditEvent: Codable, Sendable {
    let id: UUID
    let action: String
    let occurredAt: Date
    let actorUserID: UUID?
    let actorAdminID: UUID?
    let actorType: String?
    let targetType: String
    let targetID: String
    let requestID: String?
    let traceID: String?
    let ipHash: String?
    let userAgentHash: String?
    let result: String
    let reasonCode: String?
    let before: AuditPayload?
    let after: AuditPayload?
    let metadata: AuditPayload?
}
