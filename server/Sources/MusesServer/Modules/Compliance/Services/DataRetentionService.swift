import Fluent
import Foundation
import Vapor

enum DataRetentionService {
    static func run(req: Request) async throws -> RetentionRunResultDTO {
        let days = max(1, Environment.get("OBSERVABILITY_RETENTION_DAYS").flatMap(Int.init) ?? 30)
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()

        let oldTraces = try await RequestTraceRecord.query(on: req.db)
            .filter(\.$startedAt < cutoff)
            .all()
        for row in oldTraces { try await row.delete(on: req.db) }

        let oldAudits = try await AuditLogRecord.query(on: req.db)
            .filter(\.$occurredAt < cutoff)
            .all()
        for row in oldAudits { try await row.delete(on: req.db) }

        let oldErrors = try await ErrorEventRecord.query(on: req.db)
            .filter(\.$occurredAt < cutoff)
            .all()
        for row in oldErrors { try await row.delete(on: req.db) }

        let formatter = ISO8601DateFormatter()
        return RetentionRunResultDTO(
            tracesDeleted: oldTraces.count,
            auditsDeleted: oldAudits.count,
            errorsDeleted: oldErrors.count,
            cutoffISO8601: formatter.string(from: cutoff)
        )
    }
}
