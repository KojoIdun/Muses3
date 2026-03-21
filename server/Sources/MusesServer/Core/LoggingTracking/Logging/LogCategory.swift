<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
/// Canonical categories used to tag logs and error reports.
///
/// This keeps feature and platform logs queryable without hard-coding
/// arbitrary string values all over the codebase.
enum LogCategory: String, Codable, Sendable, CaseIterable {
    case application
    case request
    case telemetry
    case auth
    case security
    case database
    case networking
    case realtime
    case queue
    case worker
    case analytics
    case audit
    case diagnostics
    case persistence
    case middleware
    case error
    case unknown
=======
import Foundation

enum LogCategory: String, Codable {
    case request, telemetry, audit, security, worker, persistence, error
>>>>>>> ArchitectureRestructuring
}
