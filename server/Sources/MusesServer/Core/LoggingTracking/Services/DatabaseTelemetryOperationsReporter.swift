import Fluent
import Foundation

struct DatabaseTelemetryOperationsReporter: TelemetryOperationsReporting {
    let database: any Database
    let now: @Sendable () -> Date

    init(database: any Database, now: @escaping @Sendable () -> Date = Date.init) {
        self.database = database
        self.now = now
    }

    func summarize(since: Date?) async throws -> TelemetryOperationsSummary {
        var query = TelemetryIngestionAttemptRecord.query(on: database)
        if let since {
            query = query.filter(\.$receivedAt >= since)
        }

        let records = try await query.all()

        return TelemetryOperationsSummary(
            windowStart: since,
            windowEnd: now(),
            totalAttempts: records.count,
            acceptedCount: records.filter { $0.validationResult == "accepted" }.count,
            rejectedCount: records.filter { $0.validationResult.hasPrefix("rejected_") }.count,
            failedCount: records.filter { $0.validationResult.hasPrefix("failed_") }.count,
            retryableCount: records.filter(\.retryable).count,
            latestReceivedAt: records.map(\.receivedAt).max(),
            countsBySourceRuntime: groupedCounts(for: records, keyPath: \.sourceRuntime),
            countsByCatalogVersionStatus: groupedCounts(for: records, keyPath: \.catalogVersionStatus),
            countsByValidationResult: groupedCounts(for: records, keyPath: \.validationResult),
            countsByClientCatalogVersion: groupedOptionalCounts(for: records, keyPath: \.clientCatalogVersion),
            countsByErrorCode: groupedOptionalCounts(for: records, keyPath: \.errorCode),
            mismatchedClientCatalogVersions: Dictionary(
                grouping: records.filter { $0.catalogVersionStatus == "mismatched" },
                by: { $0.clientCatalogVersion ?? "missing" }
            ).mapValues(\.count)
        )
    }

    private func groupedCounts(
        for records: [TelemetryIngestionAttemptRecord],
        keyPath: KeyPath<TelemetryIngestionAttemptRecord, String>
    ) -> [String: Int] {
        Dictionary(grouping: records, by: { $0[keyPath: keyPath] }).mapValues(\.count)
    }

    private func groupedOptionalCounts(
        for records: [TelemetryIngestionAttemptRecord],
        keyPath: KeyPath<TelemetryIngestionAttemptRecord, String?>
    ) -> [String: Int] {
        Dictionary(grouping: records, by: { $0[keyPath: keyPath] ?? "missing" }).mapValues(\.count)
    }
}
