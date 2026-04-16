import Fluent
import Foundation
import SQLKit

struct DatabaseTelemetryOperationsReporter: TelemetryOperationsReporting {
    struct DatabaseAlertRule: Decodable {
        let id: UUID
        let ruleName: String
        let sourceRuntime: String
        let matchExpression: String
        let thresholdCount: Int
        let thresholdWindowMinutes: Int
        let severity: String
        let destination: String
        let enabled: Bool
    }

    struct IntRow: Decodable {
        let value: Int
    }

    let database: any Database
    let alertNotificationDeliverer: any AlertNotificationDelivering
    let now: @Sendable () -> Date

    init(
        database: any Database,
        alertNotificationDeliverer: any AlertNotificationDelivering = NoOpAlertNotificationDeliverer(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.database = database
        self.alertNotificationDeliverer = alertNotificationDeliverer
        self.now = now
    }

    func summarize(since: Date?) async throws -> TelemetryOperationsSummary {
        let records = try await loadRecords(since: since)

        return TelemetryOperationsSummary(
            windowStart: since,
            windowEnd: now(),
            totalAttempts: records.count,
            acceptedCount: records.filter { $0.validationResult == TelemetryValidationResultCode.accepted }.count,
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
        let acceptedCount = records.filter { $0.validationResult == TelemetryValidationResultCode.accepted }.count
        let mismatchedCount = records.filter { $0.catalogVersionStatus == "mismatched" }.count
        let missingCatalogCount = records.filter { $0.catalogVersionStatus == "missing" }.count
        let failedCount = records.filter { $0.validationResult.hasPrefix("failed_") }.count

        let acceptanceRate = rate(numerator: acceptedCount, denominator: totalAttempts)
        let mismatchRate = rate(numerator: mismatchedCount, denominator: totalAttempts)
        let missingCatalogVersionRate = rate(numerator: missingCatalogCount, denominator: totalAttempts)
        let failedIngestionRate = rate(numerator: failedCount, denominator: totalAttempts)

        let validationFailures = records.filter { $0.validationResult != TelemetryValidationResultCode.accepted }
        let groupedValidationFailures = Dictionary(grouping: validationFailures, by: \.validationResult)
        let topValidationFailures = groupedValidationFailures
            .map { TelemetryNamedCount(name: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                lhs.count == rhs.count ? lhs.name < rhs.name : lhs.count > rhs.count
            }

        let runtimeBreakdown = Dictionary(grouping: records, by: \.sourceRuntime)
            .map { runtime, runtimeRecords in
                TelemetryRuntimeReleaseHealth(
                    runtime: runtime,
                    totalAttempts: runtimeRecords.count,
                    acceptedCount: runtimeRecords.filter { $0.validationResult == TelemetryValidationResultCode.accepted }.count,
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

    func dashboardSnapshot() async throws -> TelemetryOperationsDashboardSnapshot {
        TelemetryOperationsDashboardSnapshot(
            generatedAt: now(),
            releaseHealth: try await loadRows(#"""
            SELECT
                CAST(day_bucket AS TEXT) AS "dayBucket",
                app_version AS "appVersion",
                sessions,
                error_events AS "errorEvents",
                critical_error_events AS "criticalErrorEvents",
                budget_consumed AS "budgetConsumed",
                budget_remaining AS "budgetRemaining"
            FROM ios_release_health_dashboard
            ORDER BY day_bucket DESC, app_version ASC
            LIMIT 30
            """#, as: TelemetryReleaseHealthDashboardEntry.self),
            apiRoutes: try await loadRows(#"""
            SELECT
                route_name AS "routeName",
                error_events AS "errorEvents",
                unique_fingerprints AS "uniqueFingerprints",
                actionable_events AS "actionableEvents",
                last_seen_at AS "lastSeenAt"
            FROM api_route_health_dashboard
            ORDER BY actionable_events DESC, error_events DESC, route_name ASC
            LIMIT 25
            """#, as: TelemetryAPIRouteHealthEntry.self),
            workerJobs: try await loadRows(#"""
            SELECT
                worker_name AS "workerName",
                failure_events AS "failureEvents",
                unique_fingerprints AS "uniqueFingerprints",
                retryable_failures AS "retryableFailures",
                last_seen_at AS "lastSeenAt"
            FROM worker_job_health_dashboard
            ORDER BY failure_events DESC, worker_name ASC
            LIMIT 25
            """#, as: TelemetryWorkerJobHealthEntry.self),
            dependencies: try await loadRows(#"""
            SELECT
                dependency_name AS "dependencyName",
                failure_events AS "failureEvents",
                unique_fingerprints AS "uniqueFingerprints",
                retryable_failures AS "retryableFailures",
                last_seen_at AS "lastSeenAt"
            FROM dependency_health_dashboard
            ORDER BY failure_events DESC, dependency_name ASC
            LIMIT 25
            """#, as: TelemetryDependencyHealthEntry.self),
            alertRules: try await alertRuleSummaries(),
            recentTriggers: try await recentAlertTriggers(limit: 20)
        )
    }

    func releaseErrorBudgets(limit: Int = 100) async throws -> [TelemetryReleaseErrorBudgetSummary] {
        try await loadRows("""
        SELECT
            CAST(day_bucket AS TEXT) AS "dayBucket",
            runtime,
            release_version AS "releaseVersion",
            requests_or_sessions AS "requestsOrSessions",
            error_events AS "errorEvents",
            critical_error_events AS "criticalErrorEvents",
            budget_target AS "budgetTarget",
            budget_consumed AS "budgetConsumed",
            budget_remaining AS "budgetRemaining"
        FROM release_error_budget_daily
        ORDER BY day_bucket DESC, runtime ASC, release_version ASC
        LIMIT \(max(1, limit))
        """, as: TelemetryReleaseErrorBudgetSummary.self)
    }

    // MARK: - Internal Helpers (accessible from domain extension files)

    func loadRecords(since: Date?) async throws -> [TelemetryIngestionAttemptRecord] {
        var query = TelemetryIngestionAttemptRecord.query(on: database)
        if let since {
            query = query.filter(\.$receivedAt >= since)
        }
        return try await query.all()
    }

    func groupedCounts(
        for records: [TelemetryIngestionAttemptRecord],
        keyPath: KeyPath<TelemetryIngestionAttemptRecord, String>
    ) -> [String: Int] {
        Dictionary(grouping: records, by: { $0[keyPath: keyPath] }).mapValues(\.count)
    }

    func groupedOptionalCounts(
        for records: [TelemetryIngestionAttemptRecord],
        keyPath: KeyPath<TelemetryIngestionAttemptRecord, String?>
    ) -> [String: Int] {
        Dictionary(grouping: records, by: { $0[keyPath: keyPath] ?? "missing" }).mapValues(\.count)
    }

    func loadRows<Row: Decodable>(_ query: String, as type: Row.Type) async throws -> [Row] {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return []
        }
        return try await sqlDatabase.raw("\(unsafeRaw: query)").all(decoding: type)
    }

    func sqlLiteral(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    func sqlLiteral(_ value: Date) -> String {
        sqlLiteral(ISO8601DateFormatter().string(from: value))
    }

    func nullableLiteral(_ value: String?) -> String {
        guard let value else { return "NULL" }
        return sqlLiteral(value)
    }

    func jsonLiteral(_ value: [String: String]) -> String {
        let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
        let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return "CAST(\(sqlLiteral(json)) AS jsonb)"
    }

    func rate(numerator: Int, denominator: Int) -> Double {
        guard denominator > 0 else { return 0 }
        return Double(numerator) / Double(denominator)
    }

    func releaseHealthStatus(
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
