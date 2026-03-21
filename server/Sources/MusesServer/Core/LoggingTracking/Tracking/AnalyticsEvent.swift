<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Foundation // Needed for UUID and Date metadata.

struct AnalyticsEvent: Codable, Sendable {
    let id: UUID
    let name: String
    let occurredAt: Date
    let context: LogContext
    let payload: [String: String]
=======
import Foundation
import Vapor

struct TelemetryEvent: Content {
    let id: UUID?
    let name: String
    let kind: String
    let occurredAt: Date
    let payload: [String: String]
    let requestID: String?
    let traceID: String?
    let actorID: UUID?
>>>>>>> ArchitectureRestructuring
}
