import Foundation
import Vapor

enum TelemetryOperationsLimitProfile: Sendable {
    case alertsAndQueues
    case catalogAndAnalytics

    var defaultLimit: Int {
        switch self {
        case .alertsAndQueues:
            return 20
        case .catalogAndAnalytics:
            return 100
        }
    }
}

enum TelemetryOperationsParameterSpec: Sendable {
    case triggerID
    case fingerprintID
    case incidentID
    case caseID
    case signalID

    var key: String {
        switch self {
        case .triggerID:
            return "triggerID"
        case .fingerprintID:
            return "fingerprintID"
        case .incidentID:
            return "incidentID"
        case .caseID:
            return "caseID"
        case .signalID:
            return "signalID"
        }
    }

    var invalidReason: String {
        switch self {
        case .triggerID:
            return "Invalid trigger identifier"
        case .fingerprintID:
            return "Invalid fingerprint identifier"
        case .incidentID:
            return "Invalid incident identifier"
        case .caseID:
            return "Invalid user error case identifier"
        case .signalID:
            return "Invalid abuse signal identifier"
        }
    }
}

enum TelemetryOperationsNotFoundSpec: Sendable {
    case alertTrigger
    case errorFingerprint
    case securityIncident
    case userErrorCase
    case abuseSignal

    var reason: String {
        switch self {
        case .alertTrigger:
            return "Alert trigger not found"
        case .errorFingerprint:
            return "Error fingerprint not found"
        case .securityIncident:
            return "Security incident not found"
        case .userErrorCase:
            return "User error case not found"
        case .abuseSignal:
            return "Abuse signal not found"
        }
    }
}

struct TelemetryOperationsRouteContext {
    private let req: Request
    private let reporterUnavailableReason = "Telemetry operations reporter is unavailable"

    init(_ req: Request) {
        self.req = req
    }

    func reporter() throws -> any TelemetryOperationsReporting {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: reporterUnavailableReason)
        }
        return reporter
    }

    func windowStartDate(query: TelemetryOperationsSummaryQuery) -> Date? {
        guard let hours = query.windowHours, hours > 0 else {
            return nil
        }
        return Date().addingTimeInterval(-Double(hours) * 3600)
    }

    func limit(_ profile: TelemetryOperationsLimitProfile) -> Int {
        let queryLimit = (try? req.query.get(Int.self, at: "limit")) ?? profile.defaultLimit
        return max(1, queryLimit)
    }

    func uuid(_ spec: TelemetryOperationsParameterSpec) throws -> UUID {
        guard let value = req.parameters.get(spec.key, as: UUID.self) else {
            throw Abort(.badRequest, reason: spec.invalidReason)
        }
        return value
    }

    func requireFound<T>(_ value: T?, _ spec: TelemetryOperationsNotFoundSpec) throws -> T {
        guard let value else {
            throw Abort(.notFound, reason: spec.reason)
        }
        return value
    }
}

extension TelemetryOperationsRouteContext {
    func fetchOperationsSummary() async throws -> TelemetryOperationsSummary {
        let reporter = try reporter()
        let query = try req.query.decode(TelemetryOperationsSummaryQuery.self)
        return try await reporter.summarize(since: windowStartDate(query: query))
    }

    func fetchReleaseHealth() async throws -> TelemetryReleaseHealthSummary {
        let reporter = try reporter()
        let query = try req.query.decode(TelemetryOperationsSummaryQuery.self)
        return try await reporter.releaseHealth(since: windowStartDate(query: query))
    }

    func fetchDashboardSnapshot() async throws -> TelemetryOperationsDashboardSnapshot {
        try await reporter().dashboardSnapshot()
    }

    func fetchRecentAlertTriggers() async throws -> [TelemetryAlertTriggerSummary] {
        try await reporter().recentAlertTriggers(limit: limit(.alertsAndQueues))
    }

    func acknowledgeAlertTrigger() async throws -> TelemetryAlertTriggerAcknowledgement {
        let triggerID = try uuid(.triggerID)
        let body = try req.content.decode(AlertTriggerAcknowledgementRequest.self)
        return try requireFound(
            try await reporter().acknowledgeAlertTrigger(id: triggerID, acknowledgedBy: body.acknowledgedBy),
            .alertTrigger
        )
    }

    func fetchTopErrorFingerprints() async throws -> [TelemetryErrorFingerprintSummary] {
        try await reporter().topErrorFingerprints(limit: limit(.alertsAndQueues))
    }

    func updateErrorFingerprintStatus(
        allowedStatuses: Set<String>
    ) async throws -> TelemetryErrorFingerprintStatusUpdate {
        let fingerprintID = try uuid(.fingerprintID)
        let body = try req.content.decode(ErrorFingerprintStatusUpdateRequest.self)
        guard allowedStatuses.contains(body.status) else {
            throw Abort(.badRequest, reason: "Invalid fingerprint status")
        }

        return try requireFound(
            try await reporter().updateErrorFingerprintStatus(id: fingerprintID, status: body.status, changedBy: body.changedBy),
            .errorFingerprint
        )
    }

    func fetchSecurityIncidents() async throws -> [TelemetrySecurityIncidentSummary] {
        try await reporter().securityIncidents(limit: limit(.alertsAndQueues))
    }

    func resolveSecurityIncident() async throws -> TelemetrySecurityIncidentResolution {
        let incidentID = try uuid(.incidentID)
        let body = try req.content.decode(SecurityIncidentResolutionRequest.self)
        return try requireFound(
            try await reporter().resolveSecurityIncident(id: incidentID, resolvedBy: body.resolvedBy, resolutionNote: body.resolutionNote),
            .securityIncident
        )
    }

    func fetchUserErrorCases() async throws -> [TelemetryUserErrorCaseSummary] {
        try await reporter().userErrorCases(limit: limit(.alertsAndQueues))
    }

    func resolveUserErrorCase() async throws -> TelemetryUserErrorCaseResolution {
        let caseID = try uuid(.caseID)
        let body = try req.content.decode(UserErrorCaseResolutionRequest.self)
        return try requireFound(
            try await reporter().resolveUserErrorCase(id: caseID, supportTicketID: body.supportTicketID, resolutionNotes: body.resolutionNotes),
            .userErrorCase
        )
    }

    func fetchEventCatalogEntries() async throws -> [TelemetryEventCatalogEntrySummary] {
        try await reporter().eventCatalogEntries(limit: limit(.catalogAndAnalytics))
    }

    func fetchErrorCodeCatalogEntries() async throws -> [TelemetryErrorCodeCatalogEntrySummary] {
        try await reporter().errorCodeCatalogEntries(limit: limit(.catalogAndAnalytics))
    }

    func fetchAbuseSignals() async throws -> [TelemetryAbuseSignalSummary] {
        try await reporter().abuseSignals(limit: limit(.catalogAndAnalytics))
    }

    func recordAbuseSignalAction() async throws -> TelemetryAbuseSignalActionUpdate {
        let signalID = try uuid(.signalID)
        let body = try req.content.decode(AbuseSignalActionRequest.self)
        return try requireFound(
            try await reporter().recordAbuseSignalAction(id: signalID, actionTaken: body.actionTaken),
            .abuseSignal
        )
    }

    func fetchRecentAuditLogs() async throws -> [TelemetryAuditLogSummary] {
        try await reporter().recentAuditLogs(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentRequestTraces() async throws -> [TelemetryRequestTraceSummary] {
        try await reporter().recentRequestTraces(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentClientCrashReports() async throws -> [TelemetryClientCrashReportSummary] {
        try await reporter().recentClientCrashReports(limit: limit(.catalogAndAnalytics))
    }

    func fetchSecurityIncidentTimeline() async throws -> [TelemetryIncidentTimelineEventSummary] {
        try await reporter().incidentTimeline(
            incidentID: uuid(.incidentID),
            limit: limit(.catalogAndAnalytics)
        )
    }

    func fetchRecentClientDiagnosticSnapshots() async throws -> [TelemetryClientDiagnosticSnapshotSummary] {
        try await reporter().recentClientDiagnosticSnapshots(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentPerformanceMetrics() async throws -> [TelemetryPerformanceMetricSummary] {
        try await reporter().recentPerformanceMetrics(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentAnalyticsEventFacts() async throws -> [TelemetryAnalyticsEventFactSummary] {
        try await reporter().recentAnalyticsEventFacts(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentAnalyticsSessionFacts() async throws -> [TelemetryAnalyticsSessionFactSummary] {
        try await reporter().recentAnalyticsSessionFacts(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentAnalyticsFunnelSteps() async throws -> [TelemetryAnalyticsFunnelStepSummary] {
        try await reporter().recentAnalyticsFunnelSteps(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentExperimentAssignments() async throws -> [TelemetryExperimentAssignmentSummary] {
        try await reporter().recentExperimentAssignments(limit: limit(.catalogAndAnalytics))
    }

    func fetchRecentRequestSpans() async throws -> [TelemetryRequestSpanSummary] {
        try await reporter().recentRequestSpans(limit: limit(.catalogAndAnalytics))
    }

    func fetchReleaseErrorBudgets() async throws -> [TelemetryReleaseErrorBudgetSummary] {
        try await reporter().releaseErrorBudgets(limit: limit(.catalogAndAnalytics))
    }

    func evaluateAlerts() async throws -> TelemetryAlertExecutionSummary {
        try await reporter().evaluateAlertRules()
    }
}
