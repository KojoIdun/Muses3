import Foundation
import XCTest
import XCTVapor
@testable import MusesServer

// MARK: - Shared Stubs

actor RecordingEventWriter: EventWriter {
    private(set) var events: [AnalyticsEvent] = []

    func write(_ event: AnalyticsEvent) async throws {
        events.append(event)
    }
}

actor RecordingAttemptWriter: TelemetryIngestionAttemptWriter {
    private(set) var attempts: [TelemetryIngestionAttempt] = []

    func write(_ attempt: TelemetryIngestionAttempt) async throws {
        attempts.append(attempt)
    }
}

struct StubTelemetryOperationsReporter: TelemetryOperationsReporting {
    let summary: TelemetryOperationsSummary
    let releaseHealthSummary: TelemetryReleaseHealthSummary
    let dashboardSnapshot: TelemetryOperationsDashboardSnapshot
    let recentTriggers: [TelemetryAlertTriggerSummary]
    let acknowledgement: TelemetryAlertTriggerAcknowledgement?
    let topFingerprints: [TelemetryErrorFingerprintSummary]
    let fingerprintStatusUpdate: TelemetryErrorFingerprintStatusUpdate?
    let securityIncidentSummaries: [TelemetrySecurityIncidentSummary]
    let securityIncidentResolution: TelemetrySecurityIncidentResolution?
    let userErrorCaseSummaries: [TelemetryUserErrorCaseSummary]
    let userErrorCaseResolution: TelemetryUserErrorCaseResolution?
    let eventCatalogEntrySummaries: [TelemetryEventCatalogEntrySummary]
    let errorCodeCatalogEntrySummaries: [TelemetryErrorCodeCatalogEntrySummary]
    let abuseSignalSummaries: [TelemetryAbuseSignalSummary]
    let abuseSignalActionUpdate: TelemetryAbuseSignalActionUpdate?
    let recentAuditLogSummaries: [TelemetryAuditLogSummary]
    let recentRequestTraceSummaries: [TelemetryRequestTraceSummary]
    let recentClientCrashReportSummaries: [TelemetryClientCrashReportSummary] = []
    let incidentTimelineEvents: [TelemetryIncidentTimelineEventSummary] = []
    let recentClientDiagnosticSnapshotSummaries: [TelemetryClientDiagnosticSnapshotSummary] = []
    let recentPerformanceMetricSummaries: [TelemetryPerformanceMetricSummary] = []
    let alertExecutionSummary: TelemetryAlertExecutionSummary

    func summarize(since _: Date?) async throws -> TelemetryOperationsSummary {
        summary
    }

    func releaseHealth(since _: Date?) async throws -> TelemetryReleaseHealthSummary {
        releaseHealthSummary
    }

    func dashboardSnapshot() async throws -> TelemetryOperationsDashboardSnapshot {
        dashboardSnapshot
    }

    func recentAlertTriggers(limit _: Int) async throws -> [TelemetryAlertTriggerSummary] {
        recentTriggers
    }

    func acknowledgeAlertTrigger(id _: UUID, acknowledgedBy _: String) async throws -> TelemetryAlertTriggerAcknowledgement? {
        acknowledgement
    }

    func topErrorFingerprints(limit _: Int) async throws -> [TelemetryErrorFingerprintSummary] {
        topFingerprints
    }

    func updateErrorFingerprintStatus(id _: UUID, status _: String, changedBy _: String) async throws -> TelemetryErrorFingerprintStatusUpdate? {
        fingerprintStatusUpdate
    }

    func securityIncidents(limit _: Int) async throws -> [TelemetrySecurityIncidentSummary] {
        securityIncidentSummaries
    }

    func resolveSecurityIncident(id _: UUID, resolvedBy _: String, resolutionNote _: String?) async throws -> TelemetrySecurityIncidentResolution? {
        securityIncidentResolution
    }

    func userErrorCases(limit _: Int) async throws -> [TelemetryUserErrorCaseSummary] {
        userErrorCaseSummaries
    }

    func resolveUserErrorCase(id _: UUID, supportTicketID _: String?, resolutionNotes _: String?) async throws -> TelemetryUserErrorCaseResolution? {
        userErrorCaseResolution
    }

    func eventCatalogEntries(limit _: Int) async throws -> [TelemetryEventCatalogEntrySummary] {
        eventCatalogEntrySummaries
    }

    func errorCodeCatalogEntries(limit _: Int) async throws -> [TelemetryErrorCodeCatalogEntrySummary] {
        errorCodeCatalogEntrySummaries
    }

    func abuseSignals(limit _: Int) async throws -> [TelemetryAbuseSignalSummary] {
        abuseSignalSummaries
    }

    func recordAbuseSignalAction(id _: UUID, actionTaken _: String) async throws -> TelemetryAbuseSignalActionUpdate? {
        abuseSignalActionUpdate
    }

    func recentAuditLogs(limit _: Int) async throws -> [TelemetryAuditLogSummary] {
        recentAuditLogSummaries
    }

    func recentRequestTraces(limit _: Int) async throws -> [TelemetryRequestTraceSummary] {
        recentRequestTraceSummaries
    }

    func recentClientCrashReports(limit _: Int) async throws -> [TelemetryClientCrashReportSummary] {
        recentClientCrashReportSummaries
    }

    func incidentTimeline(incidentID _: UUID, limit _: Int) async throws -> [TelemetryIncidentTimelineEventSummary] {
        incidentTimelineEvents
    }

    func recentClientDiagnosticSnapshots(limit _: Int) async throws -> [TelemetryClientDiagnosticSnapshotSummary] {
        recentClientDiagnosticSnapshotSummaries
    }

    func recentPerformanceMetrics(limit _: Int) async throws -> [TelemetryPerformanceMetricSummary] {
        recentPerformanceMetricSummaries
    }

    func evaluateAlertRules() async throws -> TelemetryAlertExecutionSummary {
        alertExecutionSummary
    }
}

// MARK: - Empty Fixture Factories

func emptySummary() -> TelemetryOperationsSummary {
    TelemetryOperationsSummary(
        windowStart: nil,
        windowEnd: Date(),
        totalAttempts: 0,
        acceptedCount: 0,
        rejectedCount: 0,
        failedCount: 0,
        retryableCount: 0,
        latestReceivedAt: nil,
        countsBySourceRuntime: [:],
        countsByCatalogVersionStatus: [:],
        countsByValidationResult: [:],
        countsByClientCatalogVersion: [:],
        countsByErrorCode: [:],
        mismatchedClientCatalogVersions: [:]
    )
}

func emptyDashboardSnapshot() -> TelemetryOperationsDashboardSnapshot {
    TelemetryOperationsDashboardSnapshot(
        generatedAt: Date(),
        releaseHealth: [],
        apiRoutes: [],
        workerJobs: [],
        dependencies: [],
        alertRules: [],
        recentTriggers: []
    )
}

func emptyAlertExecutionSummary() -> TelemetryAlertExecutionSummary {
    TelemetryAlertExecutionSummary(
        evaluatedAt: Date(),
        totalRules: 0,
        triggeredRules: 0,
        recordedTriggerCount: 0,
        deliveredNotificationCount: 0,
        results: []
    )
}

func emptyReleaseHealthSummary() -> TelemetryReleaseHealthSummary {
    TelemetryReleaseHealthSummary(
        windowStart: nil,
        windowEnd: Date(),
        totalAttempts: 0,
        acceptanceRate: 0,
        mismatchRate: 0,
        missingCatalogVersionRate: 0,
        failedIngestionRate: 0,
        status: "healthy",
        topValidationFailures: [],
        runtimeBreakdown: []
    )
}
