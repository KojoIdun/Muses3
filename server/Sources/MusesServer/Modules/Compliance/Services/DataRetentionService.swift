import Fluent
import Foundation
import Vapor

enum DataRetentionService {
    static func run(req: Request, dryRun: Bool = false) async throws -> RetentionRunResultDTO {
        let days = max(1, Environment.get("OBSERVABILITY_RETENTION_DAYS").flatMap(Int.init) ?? 30)
        return try await run(on: req.db, logger: req.logger, retentionDays: days, dryRun: dryRun)
    }

    static func run(
        on database: any Database,
        logger: Logger,
        retentionDays: Int,
        dryRun: Bool = false
    ) async throws -> RetentionRunResultDTO {
        let days = max(1, retentionDays)
        let startedAt = Date()
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: startedAt) ?? startedAt

        let oldTraces = try await RequestTraceRecord.query(on: database)
            .filter(\.$startedAt < cutoff)
            .all()

        let oldAudits = try await AuditLogRecord.query(on: database)
            .filter(\.$occurredAt < cutoff)
            .all()

        let oldErrors = try await ErrorEventRecord.query(on: database)
            .filter(\.$occurredAt < cutoff)
            .all()

        if dryRun == false {
            for row in oldTraces { try await row.delete(on: database) }
            for row in oldAudits { try await row.delete(on: database) }
            for row in oldErrors { try await row.delete(on: database) }
        }

        let executionMillis = max(0, Int(Date().timeIntervalSince(startedAt) * 1000.0))
        let formatter = ISO8601DateFormatter()
        let result = RetentionRunResultDTO(
            tracesDeleted: oldTraces.count,
            auditsDeleted: oldAudits.count,
            errorsDeleted: oldErrors.count,
            cutoffISO8601: formatter.string(from: cutoff),
            retentionDays: days,
            dryRun: dryRun,
            executionMillis: executionMillis
        )

        logger.info("compliance.retention.completed", metadata: [
            "retention_days": .string(String(days)),
            "cutoff": .string(result.cutoffISO8601),
            "traces_deleted": .string(String(result.tracesDeleted)),
            "audits_deleted": .string(String(result.auditsDeleted)),
            "errors_deleted": .string(String(result.errorsDeleted)),
            "dry_run": .string(String(result.dryRun)),
            "execution_ms": .string(String(result.executionMillis))
        ])

        return result
    }
}
