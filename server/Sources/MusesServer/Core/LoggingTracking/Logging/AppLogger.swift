<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Foundation // Needed for Date timestamps and JSON encoding.
import Logging // Needed because AppLogger wraps a swift-log Logger.
=======
import Foundation
import Vapor
>>>>>>> ArchitectureRestructuring

protocol StructuredLogger: Sendable {
    func log(_ severity: LogSeverity, category: LogCategory, message: String, context: LogContext, metadata: [String: String])
}

final class AppLogger: StructuredLogger, @unchecked Sendable {
    private let formatter: RedactedLogFormatter
    private let vaporLogger: Logger
    private let encoder: JSONEncoder

    init(logger: Logger, formatter: RedactedLogFormatter = .init()) {
        self.vaporLogger = logger
        self.formatter = formatter
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
    }

<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
    func log(
        _ severity: LogSeverity,
        category: LogCategory,
        message: String,
        context: LogContext = LogContext(),
        metadata: [String: String] = [:]
    ) {
        let event = LogEvent(
            timestamp: Date(),
            severity: severity,
            category: category,
            message: message,
            context: context,
            metadata: formatter.redact(metadata: metadata)
        )

        let rendered =
            (try? encoder.encode(event)).flatMap { String(data: $0, encoding: .utf8) }
            ?? "{\"message\":\"\(message)\"}"

        switch severity {
        case .trace, .debug:
            vaporLogger.debug("\(rendered)")
        case .info, .notice:
            vaporLogger.info("\(rendered)")
        case .warning:
            vaporLogger.warning("\(rendered)")
        case .error, .critical:
            vaporLogger.error("\(rendered)")
=======
    func log(_ severity: LogSeverity, category: LogCategory, message: String, context: LogContext, metadata: [String: String] = [:]) {
        let event = LogEvent(timestamp: Date(), severity: severity, category: category, message: message, context: context, metadata: formatter.redact(metadata: metadata))
        let rendered = (try? encoder.encode(event)).flatMap { String(data: $0, encoding: .utf8) } ?? "{\"message\":\"\(message)\"}"
        switch severity {
        case .trace, .debug: vaporLogger.debug("\(rendered)")
        case .info, .notice: vaporLogger.info("\(rendered)")
        case .warning: vaporLogger.warning("\(rendered)")
        case .error, .critical: vaporLogger.error("\(rendered)")
>>>>>>> ArchitectureRestructuring
        }
    }
}
