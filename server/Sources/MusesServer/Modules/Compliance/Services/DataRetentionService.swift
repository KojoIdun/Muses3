import Fluent
import Foundation
import Vapor

enum DataRetentionService {
    static func run(req: Request) async throws -> RetentionRunResultDTO {
        let days = max(1, Environment.get("OBSERVABILITY_RETENTION_DAYS").flatMap(Int.init) ?? 30)
        return try await run(on: req.db, logger: req.logger, retentionDays: days)
    }

    static func run(on database: any Database, logger: Logger, retentionDays: Int) async throws -> RetentionRunResultDTO {
        let days = max(1, retentionDays)
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()

        let oldTraces = try await RequestTraceRecord.query(on: database)
            .filter(\.$startedAt < cutoff)
            .all()
        for row in oldTraces { try await row.delete(on: database) }

        let oldAudits = try await AuditLogRecord.query(on: database)
            .filter(\.$occurredAt < cutoff)
            .all()
        for row in oldAudits { try await row.delete(on: database) }

        let oldErrors = try await ErrorEventRecord.query(on: database)
            .filter(\.$occurredAt < cutoff)
            .all()
        for row in oldErrors { try await row.delete(on: database) }

        let formatter = ISO8601DateFormatter()
        let result = RetentionRunResultDTO(
            tracesDeleted: oldTraces.count,
            auditsDeleted: oldAudits.count,
            errorsDeleted: oldErrors.count,
            cutoffISO8601: formatter.string(from: cutoff)
        )

        logger.info("compliance.retention.completed", metadata: [
            "retention_days": .string(String(days)),
            "cutoff": .string(result.cutoffISO8601),
            "traces_deleted": .string(String(result.tracesDeleted)),
            "audits_deleted": .string(String(result.auditsDeleted)),
            "errors_deleted": .string(String(result.errorsDeleted))
        ])

        return result
    }
}
