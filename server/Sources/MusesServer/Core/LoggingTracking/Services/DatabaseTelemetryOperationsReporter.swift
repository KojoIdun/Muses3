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
        let records = try await loadRecords(since: since)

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

    func releaseHealth(since: Date?) async throws -> TelemetryReleaseHealthSummary {
        let records = try await loadRecords(since: since)
        let totalAttempts = records.count
        let acceptedCount = records.filter { $0.validationResult == "accepted" }.count
        let mismatchedCount = records.filter { $0.catalogVersionStatus == "mismatched" }.count
        let missingCatalogCount = records.filter { $0.catalogVersionStatus == "missing" }.count
        let failedCount = records.filter { $0.validationResult.hasPrefix("failed_") }.count

        let acceptanceRate = rate(numerator: acceptedCount, denominator: totalAttempts)
        let mismatchRate = rate(numerator: mismatchedCount, denominator: totalAttempts)
        let missingCatalogVersionRate = rate(numerator: missingCatalogCount, denominator: totalAttempts)
        let failedIngestionRate = rate(numerator: failedCount, denominator: totalAttempts)

        let topValidationFailures = Dictionary(grouping: records.filter { $0.validationResult != "accepted" }, by: \.validationResult)
            .map { TelemetryNamedCount(name: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                lhs.count == rhs.count ? lhs.name < rhs.name : lhs.count > rhs.count
            }

        let runtimeBreakdown = Dictionary(grouping: records, by: \.sourceRuntime)
            .map { runtime, runtimeRecords in
                TelemetryRuntimeReleaseHealth(
                    runtime: runtime,
                    totalAttempts: runtimeRecords.count,
                    acceptedCount: runtimeRecords.filter { $0.validationResult == "accepted" }.count,
                    mismatchedCatalogCount: runtimeRecords.filter { $0.catalogVersionStatus == "mismatched" }.count,
                    missingCatalogCount: runtimeRecords.filter { $0.catalogVersionStatus == "missing" }.count,
                    failedCount: runtimeRecords.filter { $0.validationResult.hasPrefix("failed_") }.count
                )
            }
            .sorted { $0.runtime < $1.runtime }

        return TelemetryReleaseHealthSummary(
            windowStart: since,
            windowEnd: now(),
            totalAttempts: totalAttempts,
            acceptanceRate: acceptanceRate,
            mismatchRate: mismatchRate,
            missingCatalogVersionRate: missingCatalogVersionRate,
            failedIngestionRate: failedIngestionRate,
            status: releaseHealthStatus(
                mismatchRate: mismatchRate,
                missingCatalogVersionRate: missingCatalogVersionRate,
                failedIngestionRate: failedIngestionRate
            ),
            topValidationFailures: topValidationFailures,
            runtimeBreakdown: runtimeBreakdown
        )
    }

    private func loadRecords(since: Date?) async throws -> [TelemetryIngestionAttemptRecord] {
        var query = TelemetryIngestionAttemptRecord.query(on: database)
        if let since {
            query = query.filter(\.$receivedAt >= since)
        }
        return try await query.all()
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

    private func rate(numerator: Int, denominator: Int) -> Double {
        guard denominator > 0 else { return 0 }
        return Double(numerator) / Double(denominator)
    }

    private func releaseHealthStatus(
        mismatchRate: Double,
        missingCatalogVersionRate: Double,
        failedIngestionRate: Double
    ) -> String {
        if mismatchRate >= 0.25 || failedIngestionRate >= 0.15 {
            return "critical"
        }
        if mismatchRate >= 0.10 || missingCatalogVersionRate >= 0.05 || failedIngestionRate >= 0.05 {
            return "warning"
        }
        return "healthy"
    }
}
