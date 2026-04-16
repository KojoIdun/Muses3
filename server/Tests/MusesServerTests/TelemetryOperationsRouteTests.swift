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

    // MARK: - Alerts

    func testRecentAlertTriggersRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryAlertTriggerSummary(
                triggerID: UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!,
                ruleName: "payment failure spikes",
                sourceRuntime: "dependency",
                severity: "critical",
                destination: "pagerduty:commerce",
                observedCount: 24,
                status: "open",
                triggeredAt: Date(timeIntervalSince1970: 1_710_200_000),
                triggerWindowStart: Date(timeIntervalSince1970: 1_710_199_100),
                triggerWindowEnd: Date(timeIntervalSince1970: 1_710_200_000)
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: expected,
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

        try app.test(.GET, "telemetry/operations/alerts/triggers?limit=5", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryAlertTriggerSummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    func testAcknowledgeAlertTriggerRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryAlertTriggerAcknowledgement(
            triggerID: UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")!,
            status: "acknowledged",
            acknowledgedBy: "ops-oncall"
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: expected,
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

        try app.test(.POST, "telemetry/operations/alerts/triggers/CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC/acknowledge", beforeRequest: { req in
            try req.content.encode(AlertTriggerAcknowledgementRequest(acknowledgedBy: "ops-oncall"))
        }, afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryAlertTriggerAcknowledgement.self)
            XCTAssertEqual(body, expected)
        })
    }

    func testAlertEvaluationRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryAlertExecutionSummary(
            evaluatedAt: Date(timeIntervalSince1970: 1_710_200_000),
            totalRules: 2,
            triggeredRules: 1,
            recordedTriggerCount: 1,
            deliveredNotificationCount: 1,
            results: [
                TelemetryAlertExecutionResult(
                    ruleName: "payment failure spikes",
                    sourceRuntime: "dependency",
                    observedCount: 24,
                    thresholdCount: 20,
                    thresholdWindowMinutes: 15,
                    severity: "critical",
                    destination: "pagerduty:commerce",
                    triggered: true,
                    triggerRecorded: true,
                    notificationDelivered: true,
                    triggerWindowStart: Date(timeIntervalSince1970: 1_710_199_100),
                    triggerWindowEnd: Date(timeIntervalSince1970: 1_710_200_000)
                ),
                TelemetryAlertExecutionResult(
                    ruleName: "auth failure spikes",
                    sourceRuntime: "api",
                    observedCount: 5,
                    thresholdCount: 25,
                    thresholdWindowMinutes: 15,
                    severity: "error",
                    destination: "pagerduty:identity",
                    triggered: false,
                    triggerRecorded: false,
                    notificationDelivered: false,
                    triggerWindowStart: Date(timeIntervalSince1970: 1_710_199_100),
                    triggerWindowEnd: Date(timeIntervalSince1970: 1_710_200_000)
                )
            ]
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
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
            alertExecutionSummary: expected
        )
        try app.register(collection: TelemetryController())

        try app.test(.POST, "telemetry/operations/alerts/evaluate", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryAlertExecutionSummary.self)
            XCTAssertEqual(body, expected)
        })
    }

    // MARK: - Error Fingerprints

    func testTopErrorFingerprintsRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryErrorFingerprintSummary(
                fingerprintID: UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD")!,
                fingerprint: "fingerprint:payments:declined",
                currentStatus: "open",
                severity: "critical",
                title: "Payment declines spiking on checkout",
                owningTeam: "commerce",
                runbookURL: "/runbooks/commerce/payment-failures",
                runbookOwner: "commerce-oncall",
                latestErrorCode: "PAYMENT_DECLINED",
                latestMessageSanitized: "Payment provider declined checkout",
                regressionCount: 4,
                firstSeenAt: Date(timeIntervalSince1970: 1_710_150_000),
                lastSeenAt: Date(timeIntervalSince1970: 1_710_200_000)
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: expected,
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

        try app.test(.GET, "telemetry/operations/error-fingerprints?limit=10", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryErrorFingerprintSummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    func testUpdateErrorFingerprintStatusRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryErrorFingerprintStatusUpdate(
            fingerprintID: UUID(uuidString: "EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE")!,
            currentStatus: "monitoring",
            changedBy: "platform-oncall"
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: expected,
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

        try app.test(.POST, "telemetry/operations/error-fingerprints/EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE/status", beforeRequest: { req in
            try req.content.encode(ErrorFingerprintStatusUpdateRequest(status: "monitoring", changedBy: "platform-oncall"))
        }, afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryErrorFingerprintStatusUpdate.self)
            XCTAssertEqual(body, expected)
        })
    }

    func testUpdateErrorFingerprintStatusRouteRejectsUnknownStatuses() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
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

        try app.test(.POST, "telemetry/operations/error-fingerprints/EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE/status", beforeRequest: { req in
            try req.content.encode(ErrorFingerprintStatusUpdateRequest(status: "muted", changedBy: "platform-oncall"))
        }, afterResponse: { response in
            XCTAssertEqual(response.status, .badRequest)
        })
    }

    // MARK: - Security Incidents

    func testSecurityIncidentsRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetrySecurityIncidentSummary(
                incidentID: UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!,
                createdAt: Date(timeIntervalSince1970: 1_710_180_000),
                incidentType: "account_takeover",
                severity: "critical",
                status: "open",
                primaryUserID: UUID(uuidString: "11111111-2222-3333-4444-555555555555"),
                linkedAuditLogID: nil,
                linkedErrorFingerprint: "fingerprint:auth:verification",
                summary: "Repeated high-risk login attempts detected",
                resolvedAt: nil
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: nil,
            securityIncidentSummaries: expected,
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

        try app.test(.GET, "telemetry/operations/security-incidents?limit=5", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetrySecurityIncidentSummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    func testResolveSecurityIncidentRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetrySecurityIncidentResolution(
            incidentID: UUID(uuidString: "99999999-8888-7777-6666-555555555555")!,
            status: "resolved",
            resolvedAt: Date(timeIntervalSince1970: 1_710_200_100),
            resolvedBy: "trust-oncall",
            resolutionNote: "False positive after credential reset"
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: nil,
            securityIncidentSummaries: [],
            securityIncidentResolution: expected,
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

        try app.test(.POST, "telemetry/operations/security-incidents/99999999-8888-7777-6666-555555555555/resolve", beforeRequest: { req in
            try req.content.encode(SecurityIncidentResolutionRequest(resolvedBy: "trust-oncall", resolutionNote: "False positive after credential reset"))
        }, afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetrySecurityIncidentResolution.self)
            XCTAssertEqual(body, expected)
        })
    }

    // MARK: - User Error Cases

    func testUserErrorCasesRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryUserErrorCaseSummary(
                caseID: UUID(uuidString: "12121212-3434-5656-7878-909090909090")!,
                userID: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!,
                primaryFingerprintID: UUID(uuidString: "ABABABAB-ABAB-ABAB-ABAB-ABABABABABAB")!,
                openedAt: Date(timeIntervalSince1970: 1_710_150_000),
                lastSeenAt: Date(timeIntervalSince1970: 1_710_210_000),
                status: "open",
                supportTicketID: "SUP-1234",
                summary: "Creator checkout failures impacting repeat buyer",
                resolutionNotes: nil
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: nil,
            securityIncidentSummaries: [],
            securityIncidentResolution: nil,
            userErrorCaseSummaries: expected,
            userErrorCaseResolution: nil,
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/user-error-cases?limit=5", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryUserErrorCaseSummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    func testResolveUserErrorCaseRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryUserErrorCaseResolution(
            caseID: UUID(uuidString: "56565656-7878-9090-ABAB-CDCDCDCDCDCD")!,
            status: "resolved",
            supportTicketID: "SUP-9999",
            resolutionNotes: "Refund issued and payment token reset"
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: nil,
            securityIncidentSummaries: [],
            securityIncidentResolution: nil,
            userErrorCaseSummaries: [],
            userErrorCaseResolution: expected,
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.POST, "telemetry/operations/user-error-cases/56565656-7878-9090-ABAB-CDCDCDCDCDCD/resolve", beforeRequest: { req in
            try req.content.encode(UserErrorCaseResolutionRequest(supportTicketID: "SUP-9999", resolutionNotes: "Refund issued and payment token reset"))
        }, afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryUserErrorCaseResolution.self)
            XCTAssertEqual(body, expected)
        })
    }

    // MARK: - Catalog Entries

    func testEventCatalogEntriesRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryEventCatalogEntrySummary(
                eventName: "feed.presenter.screen_entered",
                eventFamily: "analytics",
                owningTeam: "mobile",
                featureArea: "feed",
                schemaVersion: 1,
                privacyClass: "behavioral",
                retentionPolicy: "30d",
                samplingPolicy: "full",
                status: "active"
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: nil,
            securityIncidentSummaries: [],
            securityIncidentResolution: nil,
            userErrorCaseSummaries: [],
            userErrorCaseResolution: nil,
            eventCatalogEntrySummaries: expected,
            errorCodeCatalogEntrySummaries: [],
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/catalog/events?limit=10", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryEventCatalogEntrySummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    func testErrorCodeCatalogEntriesRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryErrorCodeCatalogEntrySummary(
                errorCode: "PAYMENT_DECLINED",
                errorCategory: "dependency",
                severityDefault: "error",
                retryableDefault: false,
                userVisibleDefault: true,
                runbookURL: "/runbooks/commerce/payment-failures",
                runbookOwner: "commerce-oncall",
                ownerTeam: "commerce"
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
            recentTriggers: [],
            acknowledgement: nil,
            topFingerprints: [],
            fingerprintStatusUpdate: nil,
            securityIncidentSummaries: [],
            securityIncidentResolution: nil,
            userErrorCaseSummaries: [],
            userErrorCaseResolution: nil,
            eventCatalogEntrySummaries: [],
            errorCodeCatalogEntrySummaries: expected,
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/catalog/error-codes?limit=10", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryErrorCodeCatalogEntrySummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    // MARK: - Abuse Signals

    func testAbuseSignalsRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryAbuseSignalSummary(
                signalID: UUID(uuidString: "DEADBEEF-DEAD-BEEF-DEAD-BEEFDEADBEEF")!,
                occurredAt: Date(timeIntervalSince1970: 1_710_220_000),
                signalType: "credential_stuffing_detected",
                userID: UUID(uuidString: "99999999-0000-1111-2222-333333333333"),
                sessionID: "sess-abuse-1",
                deviceID: "device-abuse-1",
                requestID: "req-abuse-1",
                riskScore: 0.98,
                actionTaken: nil
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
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
            abuseSignalSummaries: expected,
            abuseSignalActionUpdate: nil,
            recentAuditLogSummaries: [],
            recentRequestTraceSummaries: [],
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/abuse-signals?limit=10", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryAbuseSignalSummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    func testRecordAbuseSignalActionRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = TelemetryAbuseSignalActionUpdate(
            signalID: UUID(uuidString: "FEEDBEEF-FEED-BEEF-FEED-BEEFFEEDBEEF")!,
            actionTaken: "challenge_required"
        )
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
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
            abuseSignalActionUpdate: expected,
            recentAuditLogSummaries: [],
            recentRequestTraceSummaries: [],
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.POST, "telemetry/operations/abuse-signals/FEEDBEEF-FEED-BEEF-FEED-BEEFFEEDBEEF/action", beforeRequest: { req in
            try req.content.encode(AbuseSignalActionRequest(actionTaken: "challenge_required"))
        }, afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode(TelemetryAbuseSignalActionUpdate.self)
            XCTAssertEqual(body, expected)
        })
    }

    // MARK: - Audit Logs

    func testRecentAuditLogsRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryAuditLogSummary(
                auditLogID: UUID(uuidString: "11112222-3333-4444-5555-666677778888")!,
                occurredAt: Date(timeIntervalSince1970: 1_710_230_000),
                actorType: "user",
                actorUserID: UUID(uuidString: "AAAAAAAA-1111-2222-3333-BBBBBBBBBBBB"),
                actorAdminID: nil,
                targetType: "profile",
                targetID: "user_123",
                actionName: "profile.edit",
                requestID: "req-audit-1",
                traceID: "trace-audit-1",
                result: "succeeded",
                reasonCode: nil
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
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
            recentAuditLogSummaries: expected,
            recentRequestTraceSummaries: [],
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/audit-logs?limit=10", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryAuditLogSummary].self)
            XCTAssertEqual(body, expected)
        })
    }

    // MARK: - Request Traces

    func testRecentRequestTracesRouteReturnsReporterSnapshot() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expected = [
            TelemetryRequestTraceSummary(
                requestID: "req-trace-1",
                traceID: "trace-1",
                routeName: "/feed",
                method: "GET",
                userID: UUID(uuidString: "CCCCCCCC-DDDD-EEEE-FFFF-000000000000"),
                statusCode: 200,
                startedAt: Date(timeIntervalSince1970: 1_710_230_000),
                endedAt: Date(timeIntervalSince1970: 1_710_230_120),
                durationMs: 120,
                dbDurationMs: 32,
                cacheDurationMs: 8,
                externalIODurationMs: 15,
                rateLimited: false,
                errorFingerprint: nil
            )
        ]
        app.telemetryOperationsReporter = StubTelemetryOperationsReporter(
            summary: emptySummary(),
            releaseHealthSummary: emptyReleaseHealthSummary(),
            dashboardSnapshot: emptyDashboardSnapshot(),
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
            recentRequestTraceSummaries: expected,
            alertExecutionSummary: emptyAlertExecutionSummary()
        )
        try app.register(collection: TelemetryController())

        try app.test(.GET, "telemetry/operations/request-traces?limit=10", afterResponse: { response in
            XCTAssertEqual(response.status, .ok)
            let body = try response.content.decode([TelemetryRequestTraceSummary].self)
            XCTAssertEqual(body, expected)
        })
    }
}
