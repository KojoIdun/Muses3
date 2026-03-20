import Foundation

struct LogEvent: Codable {
    let timestamp: Date
    let severity: LogSeverity
    let category: LogCategory
    let message: String
    let context: LogContext
    let metadata: [String: String]
}
