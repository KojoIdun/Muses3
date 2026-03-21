import Foundation
import Vapor

struct TelemetryOperationsSummary: Content, Equatable, Sendable {
    let windowStart: Date?
    let windowEnd: Date
    let totalAttempts: Int
    let acceptedCount: Int
    let rejectedCount: Int
    let failedCount: Int
    let retryableCount: Int
    let latestReceivedAt: Date?
    let countsBySourceRuntime: [String: Int]
    let countsByCatalogVersionStatus: [String: Int]
    let countsByValidationResult: [String: Int]
    let countsByClientCatalogVersion: [String: Int]
    let countsByErrorCode: [String: Int]
    let mismatchedClientCatalogVersions: [String: Int]
}

struct TelemetryNamedCount: Content, Equatable, Sendable {
    let name: String
    let count: Int
}

struct TelemetryRuntimeReleaseHealth: Content, Equatable, Sendable {
    let runtime: String
    let totalAttempts: Int
    let acceptedCount: Int
    let mismatchedCatalogCount: Int
    let missingCatalogCount: Int
    let failedCount: Int
}

struct TelemetryReleaseHealthSummary: Content, Equatable, Sendable {
    let windowStart: Date?
    let windowEnd: Date
    let totalAttempts: Int
    let acceptanceRate: Double
    let mismatchRate: Double
    let missingCatalogVersionRate: Double
    let failedIngestionRate: Double
    let status: String
    let topValidationFailures: [TelemetryNamedCount]
    let runtimeBreakdown: [TelemetryRuntimeReleaseHealth]
}

struct TelemetryReleaseHealthDashboardEntry: Content, Equatable, Sendable {
    let dayBucket: String
    let appVersion: String
    let sessions: Int
    let errorEvents: Int
    let criticalErrorEvents: Int
    let budgetConsumed: Double
    let budgetRemaining: Double
}

struct TelemetryAPIRouteHealthEntry: Content, Equatable, Sendable {
    let routeName: String
    let errorEvents: Int
    let uniqueFingerprints: Int
    let actionableEvents: Int
    let lastSeenAt: Date?
}

struct TelemetryWorkerJobHealthEntry: Content, Equatable, Sendable {
    let workerName: String
    let failureEvents: Int
    let uniqueFingerprints: Int
    let retryableFailures: Int
    let lastSeenAt: Date?
}

struct TelemetryDependencyHealthEntry: Content, Equatable, Sendable {
    let dependencyName: String
    let failureEvents: Int
    let uniqueFingerprints: Int
    let retryableFailures: Int
    let lastSeenAt: Date?
}

struct TelemetryAlertRuleSummary: Content, Equatable, Sendable {
    let ruleName: String
    let sourceRuntime: String
    let thresholdCount: Int
    let thresholdWindowMinutes: Int
    let severity: String
    let destination: String
    let enabled: Bool
}

struct TelemetryAlertTriggerSummary: Content, Equatable, Sendable {
    let triggerID: UUID
    let ruleName: String
    let sourceRuntime: String
    let severity: String
    let destination: String
    let observedCount: Int
    let status: String
    let triggeredAt: Date
    let triggerWindowStart: Date
    let triggerWindowEnd: Date
}


struct TelemetryAlertTriggerAcknowledgement: Content, Equatable, Sendable {
    let triggerID: UUID
    let status: String
    let acknowledgedBy: String
}

struct TelemetryErrorFingerprintSummary: Content, Equatable, Sendable {
    let fingerprintID: UUID
    let fingerprint: String
    let currentStatus: String
    let severity: String
    let title: String
    let owningTeam: String
    let runbookURL: String?
    let runbookOwner: String
    let latestErrorCode: String
    let latestMessageSanitized: String
    let regressionCount: Int
    let firstSeenAt: Date
    let lastSeenAt: Date
}

struct TelemetryErrorFingerprintStatusUpdate: Content, Equatable, Sendable {
    let fingerprintID: UUID
    let currentStatus: String
    let changedBy: String
}

struct TelemetrySecurityIncidentSummary: Content, Equatable, Sendable {
    let incidentID: UUID
    let createdAt: Date
    let incidentType: String
    let severity: String
    let status: String
    let primaryUserID: UUID?
    let linkedAuditLogID: UUID?
    let linkedErrorFingerprint: String?
    let summary: String
    let resolvedAt: Date?
}

struct TelemetrySecurityIncidentResolution: Content, Equatable, Sendable {
    let incidentID: UUID
    let status: String
    let resolvedAt: Date
    let resolvedBy: String
    let resolutionNote: String?
}

struct TelemetryUserErrorCaseSummary: Content, Equatable, Sendable {
    let caseID: UUID
    let userID: UUID
    let primaryFingerprintID: UUID
    let openedAt: Date
    let lastSeenAt: Date
    let status: String
    let supportTicketID: String?
    let summary: String
    let resolutionNotes: String?
}

struct TelemetryUserErrorCaseResolution: Content, Equatable, Sendable {
    let caseID: UUID
    let status: String
    let supportTicketID: String?
    let resolutionNotes: String?
}

struct TelemetryEventCatalogEntrySummary: Content, Equatable, Sendable {
    let eventName: String
    let eventFamily: String
    let owningTeam: String
    let featureArea: String
    let schemaVersion: Int
    let privacyClass: String
    let retentionPolicy: String
    let samplingPolicy: String
    let status: String
}

struct TelemetryErrorCodeCatalogEntrySummary: Content, Equatable, Sendable {
    let errorCode: String
    let errorCategory: String
    let severityDefault: String
    let retryableDefault: Bool
    let userVisibleDefault: Bool
    let runbookURL: String?
    let runbookOwner: String
    let ownerTeam: String
}

struct TelemetryAbuseSignalSummary: Content, Equatable, Sendable {
    let signalID: UUID
    let occurredAt: Date
    let signalType: String
    let userID: UUID?
    let sessionID: String?
    let deviceID: String?
    let requestID: String?
    let riskScore: Double
    let actionTaken: String?
}

struct TelemetryAbuseSignalActionUpdate: Content, Equatable, Sendable {
    let signalID: UUID
    let actionTaken: String
}

struct TelemetryAuditLogSummary: Content, Equatable, Sendable {
    let auditLogID: UUID
    let occurredAt: Date
    let actorType: String
    let actorUserID: UUID?
    let actorAdminID: UUID?
    let targetType: String
    let targetID: String
    let actionName: String
    let requestID: String?
    let traceID: String?
    let result: String
    let reasonCode: String?
}

struct TelemetryRequestTraceSummary: Content, Equatable, Sendable {
    let requestID: String
    let traceID: String
    let routeName: String
    let method: String
    let userID: UUID?
    let statusCode: Int
    let startedAt: Date
    let endedAt: Date
    let durationMs: Int
    let dbDurationMs: Int?
    let cacheDurationMs: Int?
    let externalIODurationMs: Int?
    let rateLimited: Bool
    let errorFingerprint: String?
}

struct TelemetryClientCrashReportSummary: Content, Equatable, Sendable {
    let crashReportID: UUID
    let errorEventID: UUID
    let occurredAt: Date
    let receivedAt: Date
    let errorCode: String
    let severity: String
    let appVersion: String?
    let buildNumber: String?
    let crashType: String
    let signalName: String?
    let threadName: String?
    let stacktraceSanitized: String
    let binaryImagesJSON: String?
    let lastBreadcrumbAt: Date
    let appUptimeMs: Int?
    let fingerprint: String
    let runbookOwner: String
    let owningTeam: String
}

struct TelemetryIncidentTimelineEventSummary: Content, Equatable, Sendable {
    let timelineEventID: UUID
    let incidentID: UUID
    let eventAt: Date
    let eventType: String
    let actor: String
    let detailsJSON: String?
}

struct TelemetryClientDiagnosticSnapshotSummary: Content, Equatable, Sendable {
    let snapshotID: UUID
    let userID: UUID?
    let sessionID: String?
    let deviceID: String
    let capturedAt: Date
    let appVersion: String?
    let buildNumber: String?
    let osVersion: String?
    let networkType: String?
    let batteryState: String?
    let thermalState: String?
    let memoryWarningCount: Int
    let offlineQueueDepth: Int
    let featureFlagsJSON: String?
    let snapshotJSON: String?
}

struct TelemetryPerformanceMetricSummary: Content, Equatable, Sendable {
    let metricID: UUID
    let metricName: String
    let sourceRuntime: String
    let occurredAt: Date
    let userID: UUID?
    let sessionID: String?
    let requestID: String?
    let traceID: String?
    let metricValue: Double
    let metricUnit: String
    let featureArea: String
    let dimensionsJSON: String?
}

struct TelemetryAnalyticsEventFactSummary: Content, Equatable, Sendable {
    let eventID: UUID
    let eventDate: String
    let eventName: String
    let userID: UUID?
    let anonymousID: String?
    let sessionID: String?
    let featureArea: String
    let surface: String?
    let appVersion: String?
    let osVersion: String?
    let valueNumeric: Double?
    let valueText: String?
    let propertiesJSON: String?
}

struct TelemetryAnalyticsSessionFactSummary: Content, Equatable, Sendable {
    let sessionID: String
    let userID: UUID?
    let anonymousID: String
    let startedAt: Date
    let endedAt: Date
    let durationMs: Int
    let appVersion: String?
    let platform: String
    let networkProfile: String?
    let crashed: Bool
    let foregroundCount: Int
    let screenViewCount: Int
    let errorCount: Int
    let criticalErrorCount: Int
}

struct TelemetryAnalyticsFunnelStepSummary: Content, Equatable, Sendable {
    let funnelStepID: UUID
    let funnelName: String
    let funnelRunID: String
    let userID: UUID?
    let anonymousID: String?
    let sessionID: String
    let stepName: String
    let stepOrder: Int
    let enteredAt: Date
    let completedAt: Date?
    let abandonedAt: Date?
    let exitReason: String?
}

struct TelemetryExperimentAssignmentSummary: Content, Equatable, Sendable {
    let assignmentID: UUID
    let experimentKey: String
    let variantKey: String
    let userID: UUID?
    let anonymousID: String?
    let assignedAt: Date
    let assignmentContextJSON: String?
}

struct TelemetryRequestSpanSummary: Content, Equatable, Sendable {
    let spanID: UUID
    let traceID: String
    let requestSpanID: String
    let parentSpanID: String?
    let spanType: String
    let name: String
    let startedAt: Date
    let endedAt: Date
    let durationMs: Int
    let status: String
    let metadataJSON: String?
}

struct TelemetryReleaseErrorBudgetSummary: Content, Equatable, Sendable {
    let dayBucket: String
    let runtime: String
    let releaseVersion: String
    let requestsOrSessions: Int
    let errorEvents: Int
    let criticalErrorEvents: Int
    let budgetTarget: Double
    let budgetConsumed: Double
    let budgetRemaining: Double
}

struct TelemetryOperationsDashboardSnapshot: Content, Equatable, Sendable {
    let generatedAt: Date
    let releaseHealth: [TelemetryReleaseHealthDashboardEntry]
    let apiRoutes: [TelemetryAPIRouteHealthEntry]
    let workerJobs: [TelemetryWorkerJobHealthEntry]
    let dependencies: [TelemetryDependencyHealthEntry]
    let alertRules: [TelemetryAlertRuleSummary]
    let recentTriggers: [TelemetryAlertTriggerSummary]
}

struct TelemetryAlertExecutionResult: Content, Equatable, Sendable {
    let ruleName: String
    let sourceRuntime: String
    let observedCount: Int
    let thresholdCount: Int
    let thresholdWindowMinutes: Int
    let severity: String
    let destination: String
    let triggered: Bool
    let triggerRecorded: Bool
    let notificationDelivered: Bool
    let triggerWindowStart: Date
    let triggerWindowEnd: Date
}

struct TelemetryAlertExecutionSummary: Content, Equatable, Sendable {
    let evaluatedAt: Date
    let totalRules: Int
    let triggeredRules: Int
    let recordedTriggerCount: Int
    let deliveredNotificationCount: Int
    let results: [TelemetryAlertExecutionResult]
}

protocol TelemetryOperationsReporting: Sendable {
    func summarize(since: Date?) async throws -> TelemetryOperationsSummary
    func releaseHealth(since: Date?) async throws -> TelemetryReleaseHealthSummary
    func dashboardSnapshot() async throws -> TelemetryOperationsDashboardSnapshot
    func recentAlertTriggers(limit: Int) async throws -> [TelemetryAlertTriggerSummary]
    func acknowledgeAlertTrigger(id: UUID, acknowledgedBy: String) async throws -> TelemetryAlertTriggerAcknowledgement?
    func topErrorFingerprints(limit: Int) async throws -> [TelemetryErrorFingerprintSummary]
    func updateErrorFingerprintStatus(id: UUID, status: String, changedBy: String) async throws -> TelemetryErrorFingerprintStatusUpdate?
    func securityIncidents(limit: Int) async throws -> [TelemetrySecurityIncidentSummary]
    func resolveSecurityIncident(id: UUID, resolvedBy: String, resolutionNote: String?) async throws -> TelemetrySecurityIncidentResolution?
    func userErrorCases(limit: Int) async throws -> [TelemetryUserErrorCaseSummary]
    func resolveUserErrorCase(id: UUID, supportTicketID: String?, resolutionNotes: String?) async throws -> TelemetryUserErrorCaseResolution?
    func eventCatalogEntries(limit: Int) async throws -> [TelemetryEventCatalogEntrySummary]
    func errorCodeCatalogEntries(limit: Int) async throws -> [TelemetryErrorCodeCatalogEntrySummary]
    func abuseSignals(limit: Int) async throws -> [TelemetryAbuseSignalSummary]
    func recordAbuseSignalAction(id: UUID, actionTaken: String) async throws -> TelemetryAbuseSignalActionUpdate?
    func recentAuditLogs(limit: Int) async throws -> [TelemetryAuditLogSummary]
    func recentRequestTraces(limit: Int) async throws -> [TelemetryRequestTraceSummary]
    func recentClientCrashReports(limit: Int) async throws -> [TelemetryClientCrashReportSummary]
    func incidentTimeline(incidentID: UUID, limit: Int) async throws -> [TelemetryIncidentTimelineEventSummary]
    func recentClientDiagnosticSnapshots(limit: Int) async throws -> [TelemetryClientDiagnosticSnapshotSummary]
    func recentPerformanceMetrics(limit: Int) async throws -> [TelemetryPerformanceMetricSummary]
    func recentAnalyticsEventFacts(limit: Int) async throws -> [TelemetryAnalyticsEventFactSummary]
    func recentAnalyticsSessionFacts(limit: Int) async throws -> [TelemetryAnalyticsSessionFactSummary]
    func recentAnalyticsFunnelSteps(limit: Int) async throws -> [TelemetryAnalyticsFunnelStepSummary]
    func recentExperimentAssignments(limit: Int) async throws -> [TelemetryExperimentAssignmentSummary]
    func recentRequestSpans(limit: Int) async throws -> [TelemetryRequestSpanSummary]
    func releaseErrorBudgets(limit: Int) async throws -> [TelemetryReleaseErrorBudgetSummary]
    func evaluateAlertRules() async throws -> TelemetryAlertExecutionSummary
}
