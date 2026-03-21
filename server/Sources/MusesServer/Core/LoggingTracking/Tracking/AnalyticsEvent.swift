import Foundation // Needed for UUID and Date metadata.

struct AnalyticsEvent: Codable, Sendable {
    let id: UUID
    let name: String
    let occurredAt: Date
    let context: LogContext
    let payload: [String: String]
}
