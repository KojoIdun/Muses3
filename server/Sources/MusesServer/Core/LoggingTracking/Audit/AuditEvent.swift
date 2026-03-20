import Foundation
import Vapor

struct AuditEvent: Content {
    let id: UUID
    let action: String
    let occurredAt: Date
    let actorID: UUID?
    let actorType: String?
    let requestID: String
    let traceID: String
    let metadata: [String: String]
}
