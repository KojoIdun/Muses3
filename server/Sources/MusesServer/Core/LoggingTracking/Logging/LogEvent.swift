import Foundation // Needed for Date timestamps and Codable support.

struct LogEvent: Codable, Sendable {
    let timestamp: Date
    let severity: LogSeverity
    let category: LogCategory
    let message: String
    let context: LogContext
    let metadata: [String: String]
}
