import Foundation
import Vapor

struct IncomingTelemetryEvent: Content {
    let id: UUID
    let name: String
    let occurredAt: Date
    let payload: [String: String]
    let requestID: String?
    let traceID: String?
    let actorID: UUID?
    let sourceRuntime: TelemetrySourceRuntime?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case occurredAt
        case payload
        case requestID
        case traceID
        case actorID
        case sourceRuntime = "source_runtime"
    }

    init(
        id: UUID,
        name: String,
        occurredAt: Date,
        payload: [String: String],
        requestID: String?,
        traceID: String?,
        actorID: UUID?,
        sourceRuntime: TelemetrySourceRuntime?
    ) {
        self.id = id
        self.name = name
        self.occurredAt = occurredAt
        self.payload = payload
        self.requestID = requestID
        self.traceID = traceID
        self.actorID = actorID
        self.sourceRuntime = sourceRuntime
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(UUID.self, forKey: .id)
        let name = try container.decode(String.self, forKey: .name)
        let occurredAt = try container.decode(Date.self, forKey: .occurredAt)
        let payload = try container.decode([String: String].self, forKey: .payload)
        let requestID = try container.decodeIfPresent(String.self, forKey: .requestID)
        let traceID = try container.decodeIfPresent(String.self, forKey: .traceID)
        let actorID = try container.decodeIfPresent(UUID.self, forKey: .actorID)
        let sourceRuntime = try container.decodeIfPresent(TelemetrySourceRuntime.self, forKey: .sourceRuntime)
            ?? TelemetrySourceRuntime.infer(
                runtimeHint: payload["runtime"],
                sourceHint: payload["source"],
                eventName: name
            )

        self.init(
            id: id,
            name: name,
            occurredAt: occurredAt,
            payload: payload,
            requestID: requestID,
            traceID: traceID,
            actorID: actorID,
            sourceRuntime: sourceRuntime
        )
    }
}

struct IncomingTelemetryEventBatch: Content {
    let events: [IncomingTelemetryEvent]
}

struct TelemetryBatchIngestResponse: Content {
    let deliveredIDs: [UUID]
    let failedIDsByReason: [UUID: String]
}

struct TelemetryCatalogResponse: Content {
    let catalogVersion: String
    let eventNames: [String]
    let errorCodes: [String]
}

struct TelemetryOperationsSummaryQuery: Content {
    let windowHours: Int?
}

struct AlertTriggerAcknowledgementRequest: Content {
    let acknowledgedBy: String
}

struct ErrorFingerprintStatusUpdateRequest: Content {
    let status: String
    let changedBy: String
}

struct SecurityIncidentResolutionRequest: Content {
    let resolvedBy: String
    let resolutionNote: String?
}

struct UserErrorCaseResolutionRequest: Content {
    let supportTicketID: String?
    let resolutionNotes: String?
}

struct AbuseSignalActionRequest: Content {
    let actionTaken: String
}

struct TelemetryController: RouteCollection {
    private struct AttemptContext {
        let eventID: UUID?
        let sourceRuntime: String
        let clientCatalogVersion: String?
        let payloadSizeBytes: Int
        let errorCode: String?
    }

    func boot(routes: any RoutesBuilder) throws {
        let telemetry = routes.grouped("telemetry")
        telemetry.get("catalog", use: catalog)
        telemetry.get("operations", "summary", use: operationsSummary)
        telemetry.get("operations", "release-health", use: releaseHealth)
        telemetry.get("operations", "dashboard", use: dashboardSnapshot)
        telemetry.get("operations", "alerts", "triggers", use: recentAlertTriggers)
        telemetry.post("operations", "alerts", "triggers", ":triggerID", "acknowledge", use: acknowledgeAlertTrigger)
        telemetry.get("operations", "error-fingerprints", use: topErrorFingerprints)
        telemetry.post("operations", "error-fingerprints", ":fingerprintID", "status", use: updateErrorFingerprintStatus)
        telemetry.get("operations", "security-incidents", use: securityIncidents)
        telemetry.post("operations", "security-incidents", ":incidentID", "resolve", use: resolveSecurityIncident)
        telemetry.get("operations", "user-error-cases", use: userErrorCases)
        telemetry.post("operations", "user-error-cases", ":caseID", "resolve", use: resolveUserErrorCase)
        telemetry.get("operations", "catalog", "events", use: eventCatalogEntries)
        telemetry.get("operations", "catalog", "error-codes", use: errorCodeCatalogEntries)
        telemetry.get("operations", "abuse-signals", use: abuseSignals)
        telemetry.post("operations", "abuse-signals", ":signalID", "action", use: recordAbuseSignalAction)
        telemetry.get("operations", "audit-logs", use: recentAuditLogs)
        telemetry.get("operations", "request-traces", use: recentRequestTraces)
        telemetry.get("operations", "client-crash-reports", use: recentClientCrashReports)
        telemetry.get("operations", "security-incidents", ":incidentID", "timeline", use: securityIncidentTimeline)
        telemetry.get("operations", "client-diagnostic-snapshots", use: recentClientDiagnosticSnapshots)
        telemetry.get("operations", "performance-metrics", use: recentPerformanceMetrics)
        telemetry.get("operations", "analytics-event-facts", use: recentAnalyticsEventFacts)
        telemetry.get("operations", "analytics-session-facts", use: recentAnalyticsSessionFacts)
        telemetry.get("operations", "analytics-funnel-steps", use: recentAnalyticsFunnelSteps)
        telemetry.get("operations", "experiment-assignments", use: recentExperimentAssignments)
        telemetry.get("operations", "request-spans", use: recentRequestSpans)
        telemetry.get("operations", "release-error-budgets", use: releaseErrorBudgets)
        telemetry.post("operations", "alerts", "evaluate", use: evaluateAlerts)
        telemetry.post("events", use: ingestEvent)
        telemetry.post("events", "batch", use: ingestEventBatch)
        telemetry.post("errors", use: ingestError)
        telemetry.post("errors", "batch", use: ingestErrorBatch)
        telemetry.post("performance", use: ingestPerformance)
    }


    func catalog(req _: Request) async throws -> TelemetryCatalogResponse {
        TelemetryCatalogResponse(
            catalogVersion: TelemetryCatalog.catalogVersion,
            eventNames: TelemetryCatalog.allowedEventNames.sorted(),
            errorCodes: TelemetryCatalog.allowedErrorCodes.sorted()
        )
    }

    func operationsSummary(req: Request) async throws -> TelemetryOperationsSummary {
        try await TelemetryOperationsRouteContext(req).fetchOperationsSummary()
    }

    func releaseHealth(req: Request) async throws -> TelemetryReleaseHealthSummary {
        try await TelemetryOperationsRouteContext(req).fetchReleaseHealth()
    }

    func dashboardSnapshot(req: Request) async throws -> TelemetryOperationsDashboardSnapshot {
        try await TelemetryOperationsRouteContext(req).fetchDashboardSnapshot()
    }

    func recentAlertTriggers(req: Request) async throws -> [TelemetryAlertTriggerSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentAlertTriggers()
    }

    func acknowledgeAlertTrigger(req: Request) async throws -> TelemetryAlertTriggerAcknowledgement {
        try await TelemetryOperationsRouteContext(req).acknowledgeAlertTrigger()
    }

    func topErrorFingerprints(req: Request) async throws -> [TelemetryErrorFingerprintSummary] {
        try await TelemetryOperationsRouteContext(req).fetchTopErrorFingerprints()
    }

    func updateErrorFingerprintStatus(req: Request) async throws -> TelemetryErrorFingerprintStatusUpdate {
        try await TelemetryOperationsRouteContext(req).updateErrorFingerprintStatus(
            allowedStatuses: allowedErrorFingerprintStatuses
        )
    }

    func securityIncidents(req: Request) async throws -> [TelemetrySecurityIncidentSummary] {
        try await TelemetryOperationsRouteContext(req).fetchSecurityIncidents()
    }

    func resolveSecurityIncident(req: Request) async throws -> TelemetrySecurityIncidentResolution {
        try await TelemetryOperationsRouteContext(req).resolveSecurityIncident()
    }

    func userErrorCases(req: Request) async throws -> [TelemetryUserErrorCaseSummary] {
        try await TelemetryOperationsRouteContext(req).fetchUserErrorCases()
    }

    func resolveUserErrorCase(req: Request) async throws -> TelemetryUserErrorCaseResolution {
        try await TelemetryOperationsRouteContext(req).resolveUserErrorCase()
    }

    func eventCatalogEntries(req: Request) async throws -> [TelemetryEventCatalogEntrySummary] {
        try await TelemetryOperationsRouteContext(req).fetchEventCatalogEntries()
    }

    func errorCodeCatalogEntries(req: Request) async throws -> [TelemetryErrorCodeCatalogEntrySummary] {
        try await TelemetryOperationsRouteContext(req).fetchErrorCodeCatalogEntries()
    }

    func abuseSignals(req: Request) async throws -> [TelemetryAbuseSignalSummary] {
        try await TelemetryOperationsRouteContext(req).fetchAbuseSignals()
    }

    func recordAbuseSignalAction(req: Request) async throws -> TelemetryAbuseSignalActionUpdate {
        try await TelemetryOperationsRouteContext(req).recordAbuseSignalAction()
    }

    func recentAuditLogs(req: Request) async throws -> [TelemetryAuditLogSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentAuditLogs()
    }

    func recentRequestTraces(req: Request) async throws -> [TelemetryRequestTraceSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentRequestTraces()
    }

    func recentClientCrashReports(req: Request) async throws -> [TelemetryClientCrashReportSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentClientCrashReports()
    }

    func securityIncidentTimeline(req: Request) async throws -> [TelemetryIncidentTimelineEventSummary] {
        try await TelemetryOperationsRouteContext(req).fetchSecurityIncidentTimeline()
    }

    func recentClientDiagnosticSnapshots(req: Request) async throws -> [TelemetryClientDiagnosticSnapshotSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentClientDiagnosticSnapshots()
    }

    func recentPerformanceMetrics(req: Request) async throws -> [TelemetryPerformanceMetricSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentPerformanceMetrics()
    }

    func recentAnalyticsEventFacts(req: Request) async throws -> [TelemetryAnalyticsEventFactSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentAnalyticsEventFacts()
    }

    func recentAnalyticsSessionFacts(req: Request) async throws -> [TelemetryAnalyticsSessionFactSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentAnalyticsSessionFacts()
    }

    func recentAnalyticsFunnelSteps(req: Request) async throws -> [TelemetryAnalyticsFunnelStepSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentAnalyticsFunnelSteps()
    }

    func recentExperimentAssignments(req: Request) async throws -> [TelemetryExperimentAssignmentSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentExperimentAssignments()
    }

    func recentRequestSpans(req: Request) async throws -> [TelemetryRequestSpanSummary] {
        try await TelemetryOperationsRouteContext(req).fetchRecentRequestSpans()
    }

    func releaseErrorBudgets(req: Request) async throws -> [TelemetryReleaseErrorBudgetSummary] {
        try await TelemetryOperationsRouteContext(req).fetchReleaseErrorBudgets()
    }

    func evaluateAlerts(req: Request) async throws -> TelemetryAlertExecutionSummary {
        try await TelemetryOperationsRouteContext(req).evaluateAlerts()
    }

    func ingestEvent(req: Request) async throws -> HTTPStatus {
        let event = try req.content.decode(IncomingTelemetryEvent.self)
        let result = await ingestEventPayload(event, on: req.application)
        guard let errorReason = result.errorReason else {
            return .accepted
        }
        throw Abort(result.status, reason: errorReason)
    }

    func ingestEventBatch(req: Request) async throws -> Response {
        let batch = try req.content.decode(IncomingTelemetryEventBatch.self)
        let response = await processBatch(batch.events, on: req.application, using: ingestEventPayload)
        let status: HTTPStatus = response.failedIDsByReason.isEmpty ? .accepted : .multiStatus
        return try await response.encodeResponse(status: status, for: req)
    }

    func ingestError(req: Request) async throws -> HTTPStatus {
        let event = try req.content.decode(IncomingTelemetryEvent.self)
        let result = await ingestErrorPayload(event, on: req.application)
        guard let errorReason = result.errorReason else {
            return .accepted
        }
        throw Abort(result.status, reason: errorReason)
    }

    func ingestErrorBatch(req: Request) async throws -> Response {
        let batch = try req.content.decode(IncomingTelemetryEventBatch.self)
        let response = await processBatch(batch.events, on: req.application, using: ingestErrorPayload)
        let status: HTTPStatus = response.failedIDsByReason.isEmpty ? .accepted : .multiStatus
        return try await response.encodeResponse(status: status, for: req)
    }

    func ingestPerformance(req: Request) async throws -> HTTPStatus {
        let metric = try req.content.decode(PerformanceMetric.self)
        let rejectedAttemptContext = metricAttemptContext(for: metric, payload: metric.payload)
        if let failure = ingestionPipeline.validatePerformanceMetric(metric) {
            await recordValidationFailureAttempt(
                on: req.application,
                context: rejectedAttemptContext,
                httpStatus: Int(failure.status.code),
                validationResult: failure.validationResult,
                retryable: failure.retryable
            )
            throw Abort(failure.status, reason: failure.reason)
        }
        let payload = metric.payload.merging(["duration_ms": String(metric.durationMs)]) { _, new in new }
        let event = AnalyticsEvent(
            id: UUID(),
            name: metric.name,
            occurredAt: Date(),
            context: LogContext(category: .telemetry, source: "performance"),
            payload: payload
        )
        try await ingestionPipeline.ingest(event, on: req.application)
        await runBestEffort(
            "performance metric supplemental persistence failed for \(event.id)",
            on: req.application
        ) {
            try await performanceSupplementalPersistenceStage.persistPerformanceSupplements(
                TelemetryPerformanceSupplementalPersistenceStage.PersistRequest(
                    metric: metric,
                    eventID: event.id,
                    occurredAt: event.occurredAt
                ),
                on: req.application
            )
        }
        let acceptedAttemptContext = metricAttemptContext(for: metric, payload: payload, eventID: event.id)
        await recordAcceptedAttempt(on: req.application, context: acceptedAttemptContext)
        return .accepted
    }

    private let allowedErrorFingerprintStatuses: Set<String> = ["open", "acknowledged", "monitoring", "resolved", "ignored"]
    private let ingestionPipeline = TelemetryIngestionPipeline()
    private let eventSupplementalPersistenceStage = TelemetryEventSupplementalPersistenceStage()
    private let errorSupplementalPersistenceStage = TelemetryErrorSupplementalPersistenceStage()
    private let performanceSupplementalPersistenceStage = TelemetryPerformanceSupplementalPersistenceStage()

    private func processBatch(
        _ events: [IncomingTelemetryEvent],
        on app: Application,
        using handler: (IncomingTelemetryEvent, Application) async -> (errorReason: String?, status: HTTPStatus)
    ) async -> TelemetryBatchIngestResponse {
        var deliveredIDs: [UUID] = []
        var failedIDsByReason: [UUID: String] = [:]

        for event in events {
            let result = await handler(event, app)
            if let errorReason = result.errorReason {
                failedIDsByReason[event.id] = errorReason
            } else {
                deliveredIDs.append(event.id)
            }
        }

        return TelemetryBatchIngestResponse(
            deliveredIDs: deliveredIDs,
            failedIDsByReason: failedIDsByReason
        )
    }

    private func ingestEventPayload(_ event: IncomingTelemetryEvent, on app: Application) async -> (errorReason: String?, status: HTTPStatus) {
        let attemptContext = eventAttemptContext(for: event, fallback: "event")
        if let failure = ingestionPipeline.validateEvent(event) {
            await recordValidationFailureAttempt(
                on: app,
                context: attemptContext,
                httpStatus: Int(failure.status.code),
                validationResult: failure.validationResult,
                retryable: failure.retryable
            )
            return (failure.reason, failure.status)
        }

        return await processIngestionAttempt(
            on: app,
            analyticsEvent: TelemetryIngressSupport.makeAnalyticsEvent(from: event, kind: "event"),
            attemptContext: attemptContext
        ) {
            await runBestEffort(
                "analytics event fact persistence failed for \(event.id)",
                on: app
            ) {
                try await eventSupplementalPersistenceStage.persistEventSupplements(event, on: app)
            }
        }
    }

    private func ingestErrorPayload(_ event: IncomingTelemetryEvent, on app: Application) async -> (errorReason: String?, status: HTTPStatus) {
        let initialAttemptContext = eventAttemptContext(for: event, fallback: "error")
        if let failure = ingestionPipeline.validateError(event) {
            await recordValidationFailureAttempt(
                on: app,
                context: initialAttemptContext,
                httpStatus: Int(failure.status.code),
                validationResult: failure.validationResult,
                retryable: failure.retryable,
                errorCode: failure.errorCode
            )
            return (failure.reason, failure.status)
        }

        let enrichedEvent = ingestionPipeline.enrichError(event)
        let enrichedAttemptContext = eventAttemptContext(
            for: enrichedEvent,
            fallback: "error",
            errorCode: enrichedEvent.payload["error_code"]
        )

        return await processIngestionAttempt(
            on: app,
            analyticsEvent: TelemetryIngressSupport.makeAnalyticsEvent(from: enrichedEvent, kind: "error"),
            attemptContext: enrichedAttemptContext
        ) {
            await runBestEffort(
                "error supplemental persistence failed for \(enrichedEvent.id)",
                on: app
            ) {
                try await errorSupplementalPersistenceStage.persistErrorSupplements(enrichedEvent, on: app)
            }
        }
    }

    private func processIngestionAttempt(
        on app: Application,
        analyticsEvent: AnalyticsEvent,
        attemptContext: AttemptContext,
        supplementalPersistence: () async -> Void
    ) async -> (errorReason: String?, status: HTTPStatus) {
        do {
            try await ingestionPipeline.ingest(analyticsEvent, on: app)
            await supplementalPersistence()
            await recordAcceptedAttempt(on: app, context: attemptContext)
            return (nil, .accepted)
        } catch {
            await recordIngestionWriteFailureAttempt(on: app, context: attemptContext)
            return (String(describing: error), .internalServerError)
        }
    }

    private func eventAttemptContext(
        for event: IncomingTelemetryEvent,
        fallback: String,
        errorCode: String? = nil
    ) -> AttemptContext {
        AttemptContext(
            eventID: event.id,
            sourceRuntime: TelemetryIngressSupport.runtimeValue(for: event, fallback: fallback),
            clientCatalogVersion: event.payload["catalog_version"],
            payloadSizeBytes: payloadSizeBytes(for: event),
            errorCode: errorCode
        )
    }

    private func metricAttemptContext(
        for metric: PerformanceMetric,
        payload: [String: String],
        eventID: UUID? = nil
    ) -> AttemptContext {
        AttemptContext(
            eventID: eventID,
            sourceRuntime: TelemetryIngressSupport.runtimeValue(for: payload, explicitSourceRuntime: nil, fallback: "performance"),
            clientCatalogVersion: payload["catalog_version"],
            payloadSizeBytes: payloadSizeBytes(for: metric),
            errorCode: nil
        )
    }

    private func runBestEffort(
        _ warningPrefix: String,
        on app: Application,
        operation: () async throws -> Void
    ) async {
        do {
            try await operation()
        } catch {
            app.logger.warning("\(warningPrefix): \(error)")
        }
    }

    private func recordAcceptedAttempt(on app: Application, context: AttemptContext) async {
        await recordAttempt(
            on: app,
            context: context,
            metadata: TelemetryIngestionPipeline.AttemptMetadata(
                httpStatus: Int(HTTPResponseStatus.accepted.code),
                validationResult: TelemetryValidationResultCode.accepted,
                errorCode: context.errorCode,
                retryable: false
            )
        )
    }

    private func recordValidationFailureAttempt(
        on app: Application,
        context: AttemptContext,
        httpStatus: Int,
        validationResult: String,
        retryable: Bool,
        errorCode: String? = nil
    ) async {
        await recordAttempt(
            on: app,
            context: context,
            metadata: TelemetryIngestionPipeline.AttemptMetadata(
                httpStatus: httpStatus,
                validationResult: validationResult,
                errorCode: errorCode ?? context.errorCode,
                retryable: retryable
            )
        )
    }

    private func recordIngestionWriteFailureAttempt(on app: Application, context: AttemptContext) async {
        await recordAttempt(
            on: app,
            context: context,
            metadata: TelemetryIngestionPipeline.AttemptMetadata(
                httpStatus: Int(HTTPResponseStatus.internalServerError.code),
                validationResult: TelemetryValidationResultCode.failedIngestionWrite,
                errorCode: context.errorCode,
                retryable: true
            )
        )
    }

    private func recordAttempt(
        on app: Application,
        context: AttemptContext,
        metadata: TelemetryIngestionPipeline.AttemptMetadata
    ) async {
        await ingestionPipeline.recordAttempt(
            on: app,
            request: TelemetryIngestionPipeline.AttemptRecordRequest(
                eventID: context.eventID,
                sourceRuntime: context.sourceRuntime,
                clientCatalogVersion: context.clientCatalogVersion,
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: context.clientCatalogVersion),
                metadata: metadata,
                payloadSizeBytes: context.payloadSizeBytes
            )
        )
    }

    private func payloadSizeBytes(for event: IncomingTelemetryEvent) -> Int {
        (try? JSONEncoder().encode(event).count) ?? 0
    }

    private func payloadSizeBytes(for metric: PerformanceMetric) -> Int {
        (try? JSONEncoder().encode(metric).count) ?? 0
    }

    private func catalogVersionStatus(for clientCatalogVersion: String?) -> TelemetryCatalogVersionStatus {
        TelemetryCatalogVersionStatus.classify(
            clientCatalogVersion: clientCatalogVersion,
            serverCatalogVersion: TelemetryCatalog.catalogVersion
        )
    }

}
