import Logging // Needed because AppLogger wraps a swift-log Logger.

/// Thin app-level logger façade used by middleware and future observability
/// services so call sites do not all manipulate raw `Logger` state directly.
struct AppLogger {
    private let base: Logger

    init(base: Logger) {
        self.base = base
    }

    func log(
        _ severity: LogSeverity,
        category: LogCategory,
        message: String,
        context: LogContext = LogContext(),
        metadata: [String: String] = [:]
    ) {
        let logger = base.with(context: context.merging(metadata).merging(["category": category.rawValue]))
        logger.log(level: severity.loggerLevel, "\(message)")
    }
}
