import Logging // Needed because LogSeverity bridges into swift-log's Logger.Level.

/// Canonical severity levels for app-defined log and error reporting.
///
/// Keeping this separate from `Logger.Level` gives the app a stable vocabulary
/// even if the underlying logging backend changes later.
enum LogSeverity: String, Codable, Sendable, CaseIterable {
    case trace
    case debug
    case info
    case notice
    case warning
    case error
    case critical

    /// Converts the app-defined severity into swift-log's logger level.
    var loggerLevel: Logger.Level {
        switch self {
        case .trace:
            return .trace
        case .debug:
            return .debug
        case .info:
            return .info
        case .notice:
            return .notice
        case .warning:
            return .warning
        case .error:
            return .error
        case .critical:
            return .critical
        }
    }
}
