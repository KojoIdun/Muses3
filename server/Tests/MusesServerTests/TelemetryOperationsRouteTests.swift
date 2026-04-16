import Foundation
import XCTest
import XCTVapor
@testable import MusesServer

final class TelemetryOperationsRouteTests: XCTestCase {

    func testCatalogRouteReturnsSortedEventAndErrorContracts() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/catalog", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryCatalogResponse.self)
            XCTAssertEqual(body.catalogVersion, TelemetryCatalog.catalogVersion)
            XCTAssertEqual(body.eventNames, TelemetryCatalog.allowedEventNames.sorted())
            XCTAssertEqual(body.errorCodes, TelemetryCatalog.allowedErrorCodes.sorted())
        })
    }

    func testOperationsSummaryRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryOperationsSummary(
            windowStart: Date(timeIntervalSince1970: 1_709_992_800),
            windowEnd: Date(timeIntervalSince1970: 1_710_000_000),
            totalAttempts: 4,
            acceptedCount: 2,
            rejectedCount: 1,
            failedCount: 1,
            retryableCount: 1,
            latestReceivedAt: Date(timeIntervalSince1970: 1_710_000_100),
            countsBySourceRuntime: ["ios": 3, "worker": 1],
            countsByCatalogVersionStatus: ["matched": 2, "mismatched": 1, "missing": 1],
            countsByValidationResult: [TelemetryValidationResultCode.accepted: 2, TelemetryValidationResultCode.failedIngestionWrite: 1, TelemetryValidationResultCode.rejectedUncatalogedEventName: 1],
            countsByClientCatalogVersion: [TelemetryCatalog.catalogVersion: 2, "catalog_client_v7": 1, "missing": 1],
            countsByErrorCode: ["BACKGROUND_JOB_TIMED_OUT": 1, "missing": 3],
            mismatchedClientCatalogVersions: ["catalog_client_v7": 1]
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(summary: expected, releaseHealthSummary: emptyReleaseHealthSummary(), dashboardSnapshot: emptyDashboardSnapshot(), recentTriggers: [], acknowledgement: nil, topFingerprints: [], fingerprintStatusUpdate: nil, securityIncidentSummaries: [], securityIncidentResolution: nil, userErrorCaseSummaries: [], userErrorCaseResolution: nil, eventCatalogEntrySummaries: [], errorCodeCatalogEntrySummaries: [], abuseSignalSummaries: [], abuseSignalActionUpdate: nil, recentAuditLogSummaries: [], recentRequestTraceSummaries: [], alertExecutionSummary: emptyAlertExecutionSummary())
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/summary?windowHours=2", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryOperationsSummary.self)
            XCTAssertEqual(body, expected)
        })
    }

    func testOperationsDashboardRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryOperationsDashboardSnapshot(
            generatedAt: Date(timeIntervalSince1970: 1_710_100_000),
            releaseHealth: [
                TelemetryReleaseHealthDashboardEntry(
                    dayBucket: "2026-03-20",
                    appVersion: "2026.03.20",
                    sessions: 1200,
                    errorEvents: 36,
                    criticalErrorEvents: 4,
                    budgetConsumed: 0.4,
                    budgetRemaining: 0.6
                )
            ],
            apiRoutes: [
                TelemetryAPIRouteHealthEntry(
                    routeName: "/auth/login",
                    errorEvents: 8,
                    uniqueFingerprints: 3,
                    actionableEvents: 5,
                    lastSeenAt: Date(timeIntervalSince1970: 1_710_099_500)
                )
            ],
            workerJobs: [
                TelemetryWorkerJobHealthEntry(
                    workerName: "NotificationDeliveryWorker",
                    failureEvents: 6,
                    uniqueFingerprints: 2,
                    retryableFailures: 4,
                    lastSeenAt: Date(timeIntervalSince1970: 1_710_099_000)
                )
            ],
            dependencies: [
                TelemetryDependencyHealthEntry(
                    dependencyName: "payments",
                    failureEvents: 5,
                    uniqueFingerprints: 2,
                    retryableFailures: 1,
                    lastSeenAt: Date(timeIntervalSince1970: 1_710_098_500)
                )
            ],
            alertRules: [
                TelemetryAlertRuleSummary(
                    ruleName: "payment failure spikes",
                    sourceRuntime: "dependency",
                    thresholdCount: 20,
                    thresholdWindowMinutes: 15,
                    severity: "critical",
                    destination: "pagerduty:commerce",
                    enabled: true
                )
            ],
            recentTriggers: [
                TelemetryAlertTriggerSummary(
                    triggerID: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")!,
                    ruleName: "payment failure spikes",
                    sourceRuntime: "dependency",
                    severity: "critical",
                    destination: "pagerduty:commerce",
                    observedCount: 24,
                    status: "open",
                    triggeredAt: Date(timeIntervalSince1970: 1_710_099_800),
                    triggerWindowStart: Date(timeIntervalSince1970: 1_710_099_000),
                    triggerWindowEnd: Date(timeIntervalSince1970: 1_710_099_900)
                )
            ]
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: expected,
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: nil,
            securityIncidentSummaries: [],
            securityIncidentResolution: nil,
            userErrorCaseSummaries: [],
            userErrorCaseResolution: nil,
            eventCatalogEntrySummaries: [],
            errorCodeCatalogEntrySummaries: [],
            abuseSignalSummaries: [],
            abuseSignalActionUpdate: nil,
            recentAuditLogSummaries: [],
            recentRequestTraceSummaries: [],
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/dashboard", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryOperationsDashboardSnapshot.self)
            XCTAssertEqual(body, expected)
        })
    }

    func testReleaseHealthRouteReturnsDerivedReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryReleaseHealthSummary(
            windowStart: Date(timeIntervalSince1970: 1_709_992_800),
            windowEnd: Date(timeIntervalSince1970: 1_710_000_000),
            totalAttempts: 20,
            acceptanceRate: 0.7,
            mismatchRate: 0.2,
            missingCatalogVersionRate: 0.1,
            failedIngestionRate: 0.05,
            status: "warning",
            topValidationFailures: [
                TelemetryNamedCount(name: TelemetryValidationResultCode.rejectedUncatalogedEventName, count: 3),
                TelemetryNamedCount(name: TelemetryValidationResultCode.failedIngestionWrite, count: 1)
            ],
            runtimeBreakdown: [
                TelemetryRuntimeReleaseHealth(runtime: "ios", totalAttempts: 15, acceptedCount: 11, mismatchedCatalogCount: 2, missingCatalogCount: 1, failedCount: 1),
                TelemetryRuntimeReleaseHealth(runtime: "worker", totalAttempts: 5, acceptedCount: 3, mismatchedCatalogCount: 2, missingCatalogCount: 1, failedCount: 0)
            ]
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(summary: emptySummary(), releaseHealthSummary: expected, dashboardSnapshot: emptyDashboardSnapshot(), recentTriggers: [], acknowledgement: nil, topFingerprints: [], fingerprintStatusUpdate: nil, securityIncidentSummaries: [], securityIncidentResolution: nil, userErrorCaseSummaries: [], userErrorCaseResolution: nil, eventCatalogEntrySummaries: [], errorCodeCatalogEntrySummaries: [], abuseSignalSummaries: [], abuseSignalActionUpdate: nil, recentAuditLogSummaries: [], recentRequestTraceSummaries: [], alertExecutionSummary: emptyAlertExecutionSummary())
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/release-health?windowHours=2", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryReleaseHealthSummary.self)
            XCTAssertEqual(body, expected)
        })
    }

    func testOperationsSummaryRouteRejectsNonPositiveWindows() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(summary: emptySummary(), releaseHealthSummary: emptyReleaseHealthSummary(), dashboardSnapshot: emptyDashboardSnapshot(), recentTriggers: [], acknowledgement: nil, topFingerprints: [], fingerprintStatusUpdate: nil, securityIncidentSummaries: [], securityIncidentResolution: nil, userErrorCaseSummaries: [], userErrorCaseResolution: nil, eventCatalogEntrySummaries: [], errorCodeCatalogEntrySummaries: [], abuseSignalSummaries: [], abuseSignalActionUpdate: nil, recentAuditLogSummaries: [], recentRequestTraceSummaries: [], alertExecutionSummary: emptyAlertExecutionSummary())
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/summary?windowHours=0", afterResponse: { response in
            XCTAssertEqual(response.status, .badRequest)
        })
    }
}
