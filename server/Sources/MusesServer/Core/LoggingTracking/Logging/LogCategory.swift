/// Canonical categories used to tag logs and error reports.
///
/// This keeps feature and platform logs queryable without hard-coding
/// arbitrary string values all over the codebase.
enum LogCategory: String, Codable, Sendable, CaseIterable {
    case application
    case request
    case auth
    case security
    case database
    case networking
    case realtime
    case queue
    case analytics
    case audit
    case diagnostics
    case middleware
    case unknown
}
