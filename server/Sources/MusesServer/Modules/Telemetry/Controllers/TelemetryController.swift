import Crypto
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
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try req.query.decode(TelemetryOperationsSummaryQuery.self)
        return try await reporter.summarize(since: windowStartDate(for: query.windowHours))
    }

    func releaseHealth(req: Request) async throws -> TelemetryReleaseHealthSummary {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try req.query.decode(TelemetryOperationsSummaryQuery.self)
        return try await reporter.releaseHealth(since: windowStartDate(for: query.windowHours))
    }

    func dashboardSnapshot(req: Request) async throws -> TelemetryOperationsDashboardSnapshot {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        return try await reporter.dashboardSnapshot()
    }

    func recentAlertTriggers(req: Request) async throws -> [TelemetryAlertTriggerSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentAlertTriggers(limit: max(1, query ?? 20))
    }

    func acknowledgeAlertTrigger(req: Request) async throws -> TelemetryAlertTriggerAcknowledgement {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        guard let triggerID = req.parameters.get("triggerID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid trigger identifier")
        }

        let body = try req.content.decode(AlertTriggerAcknowledgementRequest.self)
        guard let acknowledgement = try await reporter.acknowledgeAlertTrigger(id: triggerID, acknowledgedBy: body.acknowledgedBy) else {
            throw Abort(.notFound, reason: "Alert trigger not found")
        }
        return acknowledgement
    }

    func topErrorFingerprints(req: Request) async throws -> [TelemetryErrorFingerprintSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.topErrorFingerprints(limit: max(1, query ?? 20))
    }

    func updateErrorFingerprintStatus(req: Request) async throws -> TelemetryErrorFingerprintStatusUpdate {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        guard let fingerprintID = req.parameters.get("fingerprintID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid fingerprint identifier")
        }

        let body = try req.content.decode(ErrorFingerprintStatusUpdateRequest.self)
        guard allowedErrorFingerprintStatuses.contains(body.status) else {
            throw Abort(.badRequest, reason: "Invalid fingerprint status")
        }

        guard let update = try await reporter.updateErrorFingerprintStatus(id: fingerprintID, status: body.status, changedBy: body.changedBy) else {
            throw Abort(.notFound, reason: "Error fingerprint not found")
        }
        return update
    }

    func securityIncidents(req: Request) async throws -> [TelemetrySecurityIncidentSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.securityIncidents(limit: max(1, query ?? 20))
    }

    func resolveSecurityIncident(req: Request) async throws -> TelemetrySecurityIncidentResolution {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        guard let incidentID = req.parameters.get("incidentID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid incident identifier")
        }

        let body = try req.content.decode(SecurityIncidentResolutionRequest.self)
        guard let resolution = try await reporter.resolveSecurityIncident(id: incidentID, resolvedBy: body.resolvedBy, resolutionNote: body.resolutionNote) else {
            throw Abort(.notFound, reason: "Security incident not found")
        }
        return resolution
    }

    func userErrorCases(req: Request) async throws -> [TelemetryUserErrorCaseSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.userErrorCases(limit: max(1, query ?? 20))
    }

    func resolveUserErrorCase(req: Request) async throws -> TelemetryUserErrorCaseResolution {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        guard let caseID = req.parameters.get("caseID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid user error case identifier")
        }

        let body = try req.content.decode(UserErrorCaseResolutionRequest.self)
        guard let resolution = try await reporter.resolveUserErrorCase(id: caseID, supportTicketID: body.supportTicketID, resolutionNotes: body.resolutionNotes) else {
            throw Abort(.notFound, reason: "User error case not found")
        }
        return resolution
    }

    func eventCatalogEntries(req: Request) async throws -> [TelemetryEventCatalogEntrySummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.eventCatalogEntries(limit: max(1, query ?? 100))
    }

    func errorCodeCatalogEntries(req: Request) async throws -> [TelemetryErrorCodeCatalogEntrySummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.errorCodeCatalogEntries(limit: max(1, query ?? 100))
    }

    func abuseSignals(req: Request) async throws -> [TelemetryAbuseSignalSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.abuseSignals(limit: max(1, query ?? 100))
    }

    func recordAbuseSignalAction(req: Request) async throws -> TelemetryAbuseSignalActionUpdate {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        guard let signalID = req.parameters.get("signalID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid abuse signal identifier")
        }

        let body = try req.content.decode(AbuseSignalActionRequest.self)
        guard let update = try await reporter.recordAbuseSignalAction(id: signalID, actionTaken: body.actionTaken) else {
            throw Abort(.notFound, reason: "Abuse signal not found")
        }
        return update
    }

    func recentAuditLogs(req: Request) async throws -> [TelemetryAuditLogSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentAuditLogs(limit: max(1, query ?? 100))
    }

    func recentRequestTraces(req: Request) async throws -> [TelemetryRequestTraceSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentRequestTraces(limit: max(1, query ?? 100))
    }

    func recentClientCrashReports(req: Request) async throws -> [TelemetryClientCrashReportSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentClientCrashReports(limit: max(1, query ?? 100))
    }

    func securityIncidentTimeline(req: Request) async throws -> [TelemetryIncidentTimelineEventSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        guard let incidentID = req.parameters.get("incidentID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid incident identifier")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.incidentTimeline(incidentID: incidentID, limit: max(1, query ?? 100))
    }

    func recentClientDiagnosticSnapshots(req: Request) async throws -> [TelemetryClientDiagnosticSnapshotSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentClientDiagnosticSnapshots(limit: max(1, query ?? 100))
    }

    func recentPerformanceMetrics(req: Request) async throws -> [TelemetryPerformanceMetricSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentPerformanceMetrics(limit: max(1, query ?? 100))
    }

    func recentAnalyticsEventFacts(req: Request) async throws -> [TelemetryAnalyticsEventFactSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentAnalyticsEventFacts(limit: max(1, query ?? 100))
    }

    func recentAnalyticsSessionFacts(req: Request) async throws -> [TelemetryAnalyticsSessionFactSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentAnalyticsSessionFacts(limit: max(1, query ?? 100))
    }

    func recentAnalyticsFunnelSteps(req: Request) async throws -> [TelemetryAnalyticsFunnelStepSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentAnalyticsFunnelSteps(limit: max(1, query ?? 100))
    }

    func recentExperimentAssignments(req: Request) async throws -> [TelemetryExperimentAssignmentSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentExperimentAssignments(limit: max(1, query ?? 100))
    }

    func recentRequestSpans(req: Request) async throws -> [TelemetryRequestSpanSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.recentRequestSpans(limit: max(1, query ?? 100))
    }

    func releaseErrorBudgets(req: Request) async throws -> [TelemetryReleaseErrorBudgetSummary] {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        let query = try? req.query.get(Int.self, at: "limit")
        return try await reporter.releaseErrorBudgets(limit: max(1, query ?? 100))
    }

    func evaluateAlerts(req: Request) async throws -> TelemetryAlertExecutionSummary {
        guard let reporter = req.application.telemetryOperationsReporter else {
            throw Abort(.serviceUnavailable, reason: "Telemetry operations reporter is unavailable")
        }

        return try await reporter.evaluateAlertRules()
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
        guard TelemetryCatalog.contains(eventName: metric.name) else {
            await recordAttempt(
                on: req.application,
                eventID: nil,
                sourceRuntime: metric.payload["runtime"] ?? metric.payload["source"] ?? "performance",
                clientCatalogVersion: metric.payload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: metric.payload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.unprocessableEntity.code),
                validationResult: "rejected_uncataloged_metric_name",
                errorCode: nil,
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: metric)
            )
            throw Abort(.unprocessableEntity, reason: "Uncataloged telemetry metric: \(metric.name)")
        }
        let payload = metric.payload.merging(["duration_ms": String(metric.durationMs)]) { _, new in new }
        let event = AnalyticsEvent(
            id: UUID(),
            name: metric.name,
            occurredAt: Date(),
            context: LogContext(category: .telemetry, source: "performance"),
            payload: payload
        )
        try await req.application.telemetryService.ingest(event)
        do {
            try await persistPerformanceMetric(metric, eventID: event.id, on: req.application)
            try await persistRequestSpanIfPresent(for: payload, occurredAt: event.occurredAt, on: req.application)
        } catch {
            req.application.logger.warning("performance metric supplemental persistence failed for \(event.id): \(error)")
        }
        await recordAttempt(
            on: req.application,
            eventID: event.id,
            sourceRuntime: payload["runtime"] ?? payload["source"] ?? "performance",
            clientCatalogVersion: payload["catalog_version"],
            serverCatalogVersion: TelemetryCatalog.catalogVersion,
            catalogVersionStatus: catalogVersionStatus(for: payload["catalog_version"]),
            httpStatus: Int(HTTPResponseStatus.accepted.code),
            validationResult: "accepted",
            errorCode: nil,
            retryable: false,
            payloadSizeBytes: payloadSizeBytes(for: metric)
        )
        return .accepted
    }

    private let allowedErrorFingerprintStatuses: Set<String> = ["open", "acknowledged", "monitoring", "resolved", "ignored"]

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
        guard TelemetryCatalog.contains(eventName: event.name) else {
            await recordAttempt(
                on: app,
                eventID: event.id,
                sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "event",
                clientCatalogVersion: event.payload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: event.payload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.unprocessableEntity.code),
                validationResult: "rejected_uncataloged_event_name",
                errorCode: nil,
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: event)
            )
            return ("Uncataloged telemetry event: \(event.name)", .unprocessableEntity)
        }

        do {
            try await app.telemetryService.ingest(TelemetryIngressSupport.makeAnalyticsEvent(from: event, kind: "event"))
            do {
                try await persistAnalyticsEventFact(for: event, on: app)
                try await persistAnalyticsSessionFact(for: event, on: app, isErrorEvent: false)
                try await persistExperimentAssignmentIfPresent(for: event, on: app)
                try await persistAnalyticsFunnelStepIfPresent(for: event, on: app)
                try await persistRequestSpanIfPresent(for: event.payload, occurredAt: event.occurredAt, on: app)
            } catch {
                app.logger.warning("analytics event fact persistence failed for \(event.id): \(error)")
            }
            await recordAttempt(
                on: app,
                eventID: event.id,
                sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "event",
                clientCatalogVersion: event.payload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: event.payload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.accepted.code),
                validationResult: "accepted",
                errorCode: nil,
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: event)
            )
            return (nil, .accepted)
        } catch {
            await recordAttempt(
                on: app,
                eventID: event.id,
                sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "event",
                clientCatalogVersion: event.payload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: event.payload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.internalServerError.code),
                validationResult: "failed_ingestion_write",
                errorCode: nil,
                retryable: true,
                payloadSizeBytes: payloadSizeBytes(for: event)
            )
            return (String(describing: error), .internalServerError)
        }
    }

    private func ingestErrorPayload(_ event: IncomingTelemetryEvent, on app: Application) async -> (errorReason: String?, status: HTTPStatus) {
        guard TelemetryCatalog.contains(eventName: event.name) else {
            await recordAttempt(
                on: app,
                eventID: event.id,
                sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "error",
                clientCatalogVersion: event.payload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: event.payload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.unprocessableEntity.code),
                validationResult: "rejected_uncataloged_event_name",
                errorCode: event.payload["error_code"],
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: event)
            )
            return ("Uncataloged telemetry event: \(event.name)", .unprocessableEntity)
        }
        if let errorCode = event.payload["error_code"], TelemetryCatalog.contains(errorCode: errorCode) == false {
            await recordAttempt(
                on: app,
                eventID: event.id,
                sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "error",
                clientCatalogVersion: event.payload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: event.payload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.unprocessableEntity.code),
                validationResult: "rejected_uncataloged_error_code",
                errorCode: errorCode,
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: event)
            )
            return ("Uncataloged telemetry error code: \(errorCode)", .unprocessableEntity)
        }

        let enrichedPayload = TelemetryIngressSupport.enrichedErrorPayload(for: event)
        let enrichedEvent = IncomingTelemetryEvent(
            id: event.id,
            name: event.name,
            occurredAt: event.occurredAt,
            payload: enrichedPayload,
            requestID: event.requestID,
            traceID: event.traceID,
            actorID: event.actorID
        )

        do {
            try await app.telemetryService.ingest(TelemetryIngressSupport.makeAnalyticsEvent(from: enrichedEvent, kind: "error"))
            do {
                try await persistClientCrashReportIfPresent(for: enrichedEvent, on: app)
            } catch {
                app.logger.warning("client crash report persistence failed for \(enrichedEvent.id): \(error)")
            }
            do {
                try await persistErrorOccurrenceContextIfPresent(for: enrichedEvent, on: app)
                try await persistClientDiagnosticSnapshotIfPresent(for: enrichedEvent, on: app)
                try await persistAnalyticsSessionFact(for: enrichedEvent, on: app, isErrorEvent: true)
                try await persistRequestSpanIfPresent(for: enrichedEvent.payload, occurredAt: enrichedEvent.occurredAt, on: app)
                try await updateReleaseErrorBudgetIfNeeded(for: enrichedEvent, on: app)
                let fingerprintID = try await upsertErrorFingerprint(for: enrichedEvent, on: app)
                try await updateErrorFingerprintImpactDaily(for: enrichedEvent, fingerprintID: fingerprintID, on: app)
                try await upsertUserErrorCaseIfNeeded(for: enrichedEvent, fingerprintID: fingerprintID, on: app)
                try await upsertSecurityIncidentIfNeeded(for: enrichedEvent, on: app)
            } catch {
                app.logger.warning("error supplemental persistence failed for \(enrichedEvent.id): \(error)")
            }
            await recordAttempt(
                on: app,
                eventID: enrichedEvent.id,
                sourceRuntime: enrichedPayload["runtime"] ?? enrichedPayload["source"] ?? "error",
                clientCatalogVersion: enrichedPayload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: enrichedPayload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.accepted.code),
                validationResult: "accepted",
                errorCode: enrichedPayload["error_code"],
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: enrichedEvent)
            )
            return (nil, .accepted)
        } catch {
            await recordAttempt(
                on: app,
                eventID: enrichedEvent.id,
                sourceRuntime: enrichedPayload["runtime"] ?? enrichedPayload["source"] ?? "error",
                clientCatalogVersion: enrichedPayload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: enrichedPayload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.internalServerError.code),
                validationResult: "failed_ingestion_write",
                errorCode: enrichedPayload["error_code"],
                retryable: true,
                payloadSizeBytes: payloadSizeBytes(for: enrichedEvent)
            )
            return (String(describing: error), .internalServerError)
        }
    }

    private func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        serverCatalogVersion: String,
        catalogVersionStatus: TelemetryCatalogVersionStatus,
        httpStatus: Int?,
        validationResult: String,
        errorCode: String?,
        retryable: Bool,
        payloadSizeBytes: Int
    ) async {
        guard let writer = app.telemetryIngestionAttemptWriter else { return }
        try? await writer.write(
            TelemetryIngestionAttempt(
                eventID: eventID,
                sourceRuntime: sourceRuntime,
                clientCatalogVersion: clientCatalogVersion,
                serverCatalogVersion: serverCatalogVersion,
                catalogVersionStatus: catalogVersionStatus,
                receivedAt: Date(),
                httpStatus: httpStatus,
                validationResult: validationResult,
                errorCode: errorCode,
                retryable: retryable,
                payloadSizeBytes: payloadSizeBytes
            )
        )

        do {
            try await app.telemetryService.ingest(TelemetryIngressSupport.makeAnalyticsEvent(from: enrichedEvent, kind: "error"))
            do {
                try await persistClientCrashReportIfPresent(for: enrichedEvent, on: app)
            } catch {
                app.logger.warning("client crash report persistence failed for \(enrichedEvent.id): \(error)")
            }
            do {
                try await persistErrorOccurrenceContextIfPresent(for: enrichedEvent, on: app)
                try await persistClientDiagnosticSnapshotIfPresent(for: enrichedEvent, on: app)
                try await persistAnalyticsSessionFact(for: enrichedEvent, on: app, isErrorEvent: true)
                try await persistRequestSpanIfPresent(for: enrichedEvent.payload, occurredAt: enrichedEvent.occurredAt, on: app)
                try await updateReleaseErrorBudgetIfNeeded(for: enrichedEvent, on: app)
            } catch {
                app.logger.warning("error supplemental persistence failed for \(enrichedEvent.id): \(error)")
            }
            await recordAttempt(
                on: app,
                eventID: enrichedEvent.id,
                sourceRuntime: enrichedPayload["runtime"] ?? enrichedPayload["source"] ?? "error",
                clientCatalogVersion: enrichedPayload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: enrichedPayload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.accepted.code),
                validationResult: "accepted",
                errorCode: enrichedPayload["error_code"],
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: enrichedEvent)
            )
            return (nil, .accepted)
        } catch {
            await recordAttempt(
                on: app,
                eventID: enrichedEvent.id,
                sourceRuntime: enrichedPayload["runtime"] ?? enrichedPayload["source"] ?? "error",
                clientCatalogVersion: enrichedPayload["catalog_version"],
                serverCatalogVersion: TelemetryCatalog.catalogVersion,
                catalogVersionStatus: catalogVersionStatus(for: enrichedPayload["catalog_version"]),
                httpStatus: Int(HTTPResponseStatus.internalServerError.code),
                validationResult: "failed_ingestion_write",
                errorCode: enrichedPayload["error_code"],
                retryable: true,
                payloadSizeBytes: payloadSizeBytes(for: enrichedEvent)
            )
            return (String(describing: error), .internalServerError)
        }
    }

    private func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        serverCatalogVersion: String,
        catalogVersionStatus: TelemetryCatalogVersionStatus,
        httpStatus: Int?,
        validationResult: String,
        errorCode: String?,
        retryable: Bool,
        payloadSizeBytes: Int
    ) async {
        guard let writer = app.telemetryIngestionAttemptWriter else { return }
        try? await writer.write(
            TelemetryIngestionAttempt(
                eventID: eventID,
                sourceRuntime: sourceRuntime,
                clientCatalogVersion: clientCatalogVersion,
                serverCatalogVersion: serverCatalogVersion,
                catalogVersionStatus: catalogVersionStatus,
                receivedAt: Date(),
                httpStatus: httpStatus,
                validationResult: validationResult,
                errorCode: errorCode,
                retryable: retryable,
                payloadSizeBytes: payloadSizeBytes
            )
        )
    }

    private func payloadSizeBytes(for event: IncomingTelemetryEvent) -> Int {
        (try? JSONEncoder().encode(event).count) ?? 0
    }

    private func payloadSizeBytes(for event: IncomingTelemetryEvent) -> Int {
        (try? JSONEncoder().encode(event).count) ?? 0
    }

    private func payloadSizeBytes(for metric: PerformanceMetric) -> Int {
        (try? JSONEncoder().encode(metric).count) ?? 0
    }

    private func persistClientCrashReportIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard TelemetryIngressSupport.isClientCrashReport(event) else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let stacktrace = event.payload["stacktrace_sanitized"]
            ?? event.payload["stacktrace"]
            ?? event.payload["stack_top"]
            ?? event.payload["top_frame"]
            ?? event.payload["message"]
            ?? event.name
        let lastBreadcrumbAt = parseDate(event.payload["last_breadcrumb_at"]) ?? event.occurredAt
        let binaryImagesJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["binary_images_json"])

        let insert = """
        INSERT INTO client_crash_report
            (id, error_event_id, crash_type, signal_name, thread_name, stacktrace_sanitized, binary_images_json, last_breadcrumb_at, app_uptime_ms)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.payload["crash_type"] ?? event.payload["exception_type"] ?? "client_crash")),
                \(nullableLiteral(event.payload["signal_name"])),
                \(nullableLiteral(event.payload["thread_name"])),
                \(sqlLiteral(stacktrace)),
                \(jsonColumnLiteral(binaryImagesJSON)),
                \(sqlLiteral(lastBreadcrumbAt)),
                \(nullableIntLiteral(event.payload["app_uptime_ms"]))
            )
        ON CONFLICT (error_event_id) DO UPDATE SET
            crash_type = EXCLUDED.crash_type,
            signal_name = EXCLUDED.signal_name,
            thread_name = EXCLUDED.thread_name,
            stacktrace_sanitized = EXCLUDED.stacktrace_sanitized,
            binary_images_json = EXCLUDED.binary_images_json,
            last_breadcrumb_at = EXCLUDED.last_breadcrumb_at,
            app_uptime_ms = EXCLUDED.app_uptime_ms
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func persistAnalyticsEventFact(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let propertiesJSON = compactPayloadJSON(event.payload)
        let eventDate = isoDateString(from: event.occurredAt)
        let userID = event.actorID?.uuidString ?? event.payload["user_id"]
        let insert = """
        INSERT INTO analytics_event_fact
            (id, event_id, event_date, event_name, user_id, anonymous_id, session_id, experiment_assignment_id, feature_area, surface, country_code, app_version, os_version, device_class, value_numeric, value_text, properties_json)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(eventDate)),
                \(sqlLiteral(event.name)),
                \(nullableUUIDLiteral(userID)),
                \(nullableLiteral(event.payload["anonymous_id"])),
                \(nullableLiteral(event.payload["session_id"])),
                \(nullableUUIDLiteral(event.payload["experiment_assignment_id"])),
                \(sqlLiteral(event.payload["feature_area"] ?? inferredFeatureArea(for: event.name))),
                \(nullableLiteral(event.payload["surface"] ?? event.payload["screen_or_route"] ?? event.payload["route"])),
                \(nullableLiteral(event.payload["country_code"])),
                \(nullableLiteral(event.payload["app_version"])),
                \(nullableLiteral(event.payload["os_version"])),
                \(nullableLiteral(event.payload["device_class"])),
                \(nullableDoubleLiteral(event.payload["value_numeric"] ?? event.payload["duration_ms"])),
                \(nullableLiteral(event.payload["value_text"])),
                \(jsonColumnLiteral(propertiesJSON))
            )
        ON CONFLICT (event_id) DO NOTHING
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func persistPerformanceMetric(_ metric: PerformanceMetric, eventID: UUID, on app: Application) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let dimensionsJSON = compactPayloadJSON(metric.payload)
        let insert = """
        INSERT INTO performance_metric_stream
            (id, metric_name, source_runtime, occurred_at, user_id, session_id, request_id, trace_id, metric_value, metric_unit, feature_area, dimensions_json)
        VALUES
            (
                \(sqlLiteral(eventID.uuidString))::uuid,
                \(sqlLiteral(metric.name)),
                \(sqlLiteral(metric.payload["runtime"] ?? metric.payload["source"] ?? "performance")),
                \(sqlLiteral(Date())),
                \(nullableUUIDLiteral(metric.payload["user_id"])),
                \(nullableLiteral(metric.payload["session_id"])),
                \(nullableLiteral(metric.payload["request_id"])),
                \(nullableLiteral(metric.payload["trace_id"])),
                \(Double(metric.durationMs)),
                'milliseconds',
                \(sqlLiteral(metric.payload["feature_area"] ?? inferredFeatureArea(for: metric.name))),
                \(jsonColumnLiteral(dimensionsJSON))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func persistAnalyticsSessionFact(
        for event: IncomingTelemetryEvent,
        on app: Application,
        isErrorEvent: Bool
    ) async throws {
        guard let sessionID = event.payload["session_id"], sessionID.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let anonymousID = event.payload["anonymous_id"] ?? sessionID
        let foregroundIncrement = event.name == "app.lifecycle.foregrounded" ? 1 : 0
        let screenViewIncrement = event.name.contains("screen") || event.name == "navigation.screen_shown" ? 1 : 0
        let errorIncrement = isErrorEvent ? 1 : 0
        let criticalErrorIncrement = isErrorEvent && event.payload["severity"] == "critical" ? 1 : 0
        let platform = event.payload["runtime"] ?? event.payload["source"] ?? "unknown"
        let insert = """
        INSERT INTO analytics_session_fact
            (id, session_id, user_id, anonymous_id, started_at, ended_at, duration_ms, app_version, platform, network_profile, crashed, foreground_count, screen_view_count, error_count, critical_error_count)
        VALUES
            (
                \(sqlLiteral(sessionID)),
                \(sqlLiteral(sessionID)),
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(sqlLiteral(anonymousID)),
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.occurredAt)),
                0,
                \(nullableLiteral(event.payload["app_version"])),
                \(sqlLiteral(platform)),
                \(nullableLiteral(event.payload["network_type"])),
                \(boolLiteral(TelemetryIngressSupport.isClientCrashReport(event))),
                \(foregroundIncrement),
                \(screenViewIncrement),
                \(errorIncrement),
                \(criticalErrorIncrement)
            )
        ON CONFLICT (session_id) DO UPDATE SET
            user_id = COALESCE(analytics_session_fact.user_id, EXCLUDED.user_id),
            ended_at = GREATEST(analytics_session_fact.ended_at, EXCLUDED.ended_at),
            duration_ms = GREATEST(
                analytics_session_fact.duration_ms,
                CAST(EXTRACT(EPOCH FROM (GREATEST(analytics_session_fact.ended_at, EXCLUDED.ended_at) - LEAST(analytics_session_fact.started_at, EXCLUDED.started_at))) * 1000 AS INTEGER)
            ),
            app_version = COALESCE(EXCLUDED.app_version, analytics_session_fact.app_version),
            network_profile = COALESCE(EXCLUDED.network_profile, analytics_session_fact.network_profile),
            crashed = analytics_session_fact.crashed OR EXCLUDED.crashed,
            foreground_count = analytics_session_fact.foreground_count + EXCLUDED.foreground_count,
            screen_view_count = analytics_session_fact.screen_view_count + EXCLUDED.screen_view_count,
            error_count = analytics_session_fact.error_count + EXCLUDED.error_count,
            critical_error_count = analytics_session_fact.critical_error_count + EXCLUDED.critical_error_count
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func persistExperimentAssignmentIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let experimentKey = event.payload["experiment_key"],
              let variantKey = event.payload["variant_key"],
              experimentKey.isEmpty == false,
              variantKey.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let contextJSON = compactPayloadJSON(event.payload)
        let insert = """
        INSERT INTO analytics_experiment_assignment
            (id, experiment_key, variant_key, user_id, anonymous_id, assigned_at, assignment_context_json)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(experimentKey)),
                \(sqlLiteral(variantKey)),
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(nullableLiteral(event.payload["anonymous_id"])),
                \(sqlLiteral(event.occurredAt)),
                \(jsonColumnLiteral(contextJSON))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func persistAnalyticsFunnelStepIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let funnelName = event.payload["funnel_name"],
              let funnelRunID = event.payload["funnel_run_id"],
              let sessionID = event.payload["session_id"],
              let stepName = event.payload["step_name"],
              let stepOrderRaw = event.payload["step_order"],
              let stepOrder = Int(stepOrderRaw),
              funnelName.isEmpty == false,
              funnelRunID.isEmpty == false,
              sessionID.isEmpty == false,
              stepName.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let completedAt = parseDate(event.payload["completed_at"])
        let abandonedAt = parseDate(event.payload["abandoned_at"])
        let insert = """
        INSERT INTO analytics_funnel_step_fact
            (id, funnel_name, funnel_run_id, user_id, anonymous_id, session_id, step_name, step_order, entered_at, completed_at, abandoned_at, exit_reason, experiment_assignment_id)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(funnelName)),
                \(sqlLiteral(funnelRunID)),
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(nullableLiteral(event.payload["anonymous_id"])),
                \(sqlLiteral(sessionID)),
                \(sqlLiteral(stepName)),
                \(stepOrder),
                \(sqlLiteral(parseDate(event.payload["entered_at"]) ?? event.occurredAt)),
                \(nullableDateLiteral(completedAt)),
                \(nullableDateLiteral(abandonedAt)),
                \(nullableLiteral(event.payload["exit_reason"])),
                \(nullableUUIDLiteral(event.payload["experiment_assignment_id"]))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func persistRequestSpanIfPresent(
        for payload: [String: String],
        occurredAt: Date,
        on app: Application
    ) async throws {
        guard let traceID = payload["trace_id"],
              let spanID = payload["span_id"],
              traceID.isEmpty == false,
              spanID.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let metadataJSON = compactPayloadJSON(payload)
        let durationMs = Int(payload["duration_ms"] ?? "") ?? Int(payload["db_duration_ms"] ?? "") ?? 0
        let endedAt = parseDate(payload["ended_at"]) ?? occurredAt
        let startedAt = parseDate(payload["started_at"]) ?? endedAt.addingTimeInterval(-Double(durationMs) / 1000)
        let insert = """
        INSERT INTO request_span
            (id, trace_id, span_id, parent_span_id, span_type, name, started_at, ended_at, duration_ms, status, metadata_json)
        VALUES
            (
                \(sqlLiteral(requestSpanRowID(traceID: traceID, spanID: spanID).uuidString))::uuid,
                \(sqlLiteral(traceID)),
                \(sqlLiteral(spanID)),
                \(nullableLiteral(payload["parent_span_id"])),
                \(sqlLiteral(payload["span_type"] ?? "application")),
                \(sqlLiteral(payload["span_name"] ?? payload["operation"] ?? payload["route"] ?? payload["screen_or_route"] ?? "telemetry")),
                \(sqlLiteral(startedAt)),
                \(sqlLiteral(endedAt)),
                \(durationMs),
                \(sqlLiteral(payload["status"] ?? payload["span_status"] ?? "ok")),
                \(jsonColumnLiteral(metadataJSON))
            )
        ON CONFLICT (trace_id, span_id) DO UPDATE SET
            parent_span_id = EXCLUDED.parent_span_id,
            span_type = EXCLUDED.span_type,
            name = EXCLUDED.name,
            started_at = LEAST(request_span.started_at, EXCLUDED.started_at),
            ended_at = GREATEST(request_span.ended_at, EXCLUDED.ended_at),
            duration_ms = GREATEST(request_span.duration_ms, EXCLUDED.duration_ms),
            status = EXCLUDED.status,
            metadata_json = EXCLUDED.metadata_json
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func updateReleaseErrorBudgetIfNeeded(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let runtime = event.payload["runtime"] ?? event.payload["source"] ?? "unknown"
        let releaseVersion = event.payload["app_version"] ?? event.payload["server_release"] ?? "unknown"
        let dayBucket = isoDateString(from: event.occurredAt)
        let criticalIncrement = event.payload["severity"] == "critical" ? 1 : 0
        let sessionOrRequestSeed = ((event.payload["session_id"] != nil) || (event.payload["request_id"] != nil)) ? 1 : 0
        let insert = """
        INSERT INTO release_error_budget_daily
            (id, day_bucket, runtime, release_version, requests_or_sessions, error_events, critical_error_events, budget_target, budget_consumed, budget_remaining)
        VALUES
            (
                \(sqlLiteral(releaseBudgetRowID(dayBucket: dayBucket, runtime: runtime, releaseVersion: releaseVersion).uuidString))::uuid,
                \(sqlLiteral(dayBucket)),
                \(sqlLiteral(runtime)),
                \(sqlLiteral(releaseVersion)),
                \(sessionOrRequestSeed),
                1,
                \(criticalIncrement),
                0.01,
                \(criticalIncrement > 0 ? 1.0 : 0.1),
                \(criticalIncrement > 0 ? 0.0 : 0.9)
            )
        ON CONFLICT (day_bucket, runtime, release_version) DO UPDATE SET
            requests_or_sessions = GREATEST(release_error_budget_daily.requests_or_sessions, EXCLUDED.requests_or_sessions),
            error_events = release_error_budget_daily.error_events + 1,
            critical_error_events = release_error_budget_daily.critical_error_events + EXCLUDED.critical_error_events,
            budget_consumed = LEAST(
                1.0,
                (release_error_budget_daily.error_events + 1)::double precision
                / GREATEST(1, GREATEST(release_error_budget_daily.requests_or_sessions, EXCLUDED.requests_or_sessions))::double precision
                / 0.01
            ),
            budget_remaining = GREATEST(
                0.0,
                1.0 - LEAST(
                    1.0,
                    (release_error_budget_daily.error_events + 1)::double precision
                    / GREATEST(1, GREATEST(release_error_budget_daily.requests_or_sessions, EXCLUDED.requests_or_sessions))::double precision
                    / 0.01
                )
            )
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func upsertErrorFingerprint(for event: IncomingTelemetryEvent, on app: Application) async throws -> UUID? {
        guard let fingerprint = event.payload["error_fingerprint"], fingerprint.isEmpty == false else {
            return nil
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return nil
        }

        let fingerprintID = stableUUID(namespace: "error-fingerprint", value: fingerprint)
        let title = event.payload["title"]
            ?? event.payload["error_title"]
            ?? event.payload["error_code"]
            ?? event.name
        let insert = """
        INSERT INTO error_fingerprint
            (id, fingerprint, first_seen_at, last_seen_at, current_status, severity, title, owning_team, runbook_url, runbook_owner, latest_error_code, latest_message_sanitized, regression_count)
        VALUES
            (
                \(sqlLiteral(fingerprintID.uuidString))::uuid,
                \(sqlLiteral(fingerprint)),
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.occurredAt)),
                'open',
                \(sqlLiteral(event.payload["severity"] ?? "error")),
                \(sqlLiteral(title)),
                \(sqlLiteral(event.payload["owning_team"] ?? "platform")),
                \(nullableLiteral(event.payload["runbook_url"])),
                \(sqlLiteral(event.payload["runbook_owner"] ?? "platform-oncall")),
                \(sqlLiteral(event.payload["error_code"] ?? event.name)),
                \(sqlLiteral(event.payload["message"] ?? event.payload["stacktrace_sanitized"] ?? event.name)),
                1
            )
        ON CONFLICT (fingerprint) DO UPDATE SET
            last_seen_at = GREATEST(error_fingerprint.last_seen_at, EXCLUDED.last_seen_at),
            severity = EXCLUDED.severity,
            title = EXCLUDED.title,
            owning_team = EXCLUDED.owning_team,
            runbook_url = EXCLUDED.runbook_url,
            runbook_owner = EXCLUDED.runbook_owner,
            latest_error_code = EXCLUDED.latest_error_code,
            latest_message_sanitized = EXCLUDED.latest_message_sanitized,
            regression_count = error_fingerprint.regression_count + 1
        """
        try await sqlDatabase.raw(insert).run()
        return fingerprintID
    }

    private func updateErrorFingerprintImpactDaily(
        for event: IncomingTelemetryEvent,
        fingerprintID: UUID?,
        on app: Application
    ) async throws {
        guard let fingerprintID, let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let dayBucket = isoDateString(from: event.occurredAt)
        let userIncrement = event.payload["user_id"] != nil || event.actorID != nil ? 1 : 0
        let sessionIncrement = event.payload["session_id"] != nil ? 1 : 0
        let requestIncrement = event.payload["request_id"] != nil ? 1 : 0
        let crashIncrement = TelemetryIngressSupport.isClientCrashReport(event) ? 1 : 0
        let criticalIncrement = event.payload["severity"] == "critical" ? 1 : 0
        let insert = """
        INSERT INTO error_fingerprint_impact_daily
            (id, fingerprint_id, day_bucket, occurrence_count, affected_users, affected_sessions, affected_requests, crash_count, critical_count)
        VALUES
            (
                \(sqlLiteral(stableUUID(namespace: "error-fingerprint-impact", value: "\(fingerprintID.uuidString):\(dayBucket)").uuidString))::uuid,
                \(sqlLiteral(fingerprintID.uuidString))::uuid,
                \(sqlLiteral(dayBucket)),
                1,
                \(userIncrement),
                \(sessionIncrement),
                \(requestIncrement),
                \(crashIncrement),
                \(criticalIncrement)
            )
        ON CONFLICT (fingerprint_id, day_bucket) DO UPDATE SET
            occurrence_count = error_fingerprint_impact_daily.occurrence_count + 1,
            affected_users = error_fingerprint_impact_daily.affected_users + EXCLUDED.affected_users,
            affected_sessions = error_fingerprint_impact_daily.affected_sessions + EXCLUDED.affected_sessions,
            affected_requests = error_fingerprint_impact_daily.affected_requests + EXCLUDED.affected_requests,
            crash_count = error_fingerprint_impact_daily.crash_count + EXCLUDED.crash_count,
            critical_count = error_fingerprint_impact_daily.critical_count + EXCLUDED.critical_count
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func upsertUserErrorCaseIfNeeded(
        for event: IncomingTelemetryEvent,
        fingerprintID: UUID?,
        on app: Application
    ) async throws {
        guard let fingerprintID,
              let userIDValue = event.payload["user_id"] ?? event.actorID?.uuidString,
              UUID(uuidString: userIDValue) != nil,
              let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let userID = userIDValue
        let caseID = stableUUID(namespace: "user-error-case", value: "\(userID):\(fingerprintID.uuidString)")
        let summary = event.payload["message"] ?? event.payload["error_code"] ?? event.name
        let insert = """
        INSERT INTO user_error_case
            (id, user_id, primary_fingerprint_id, opened_at, last_seen_at, status, support_ticket_id, summary, resolution_notes)
        VALUES
            (
                \(sqlLiteral(caseID.uuidString))::uuid,
                \(sqlLiteral(userID))::uuid,
                \(sqlLiteral(fingerprintID.uuidString))::uuid,
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.occurredAt)),
                'open',
                NULL,
                \(sqlLiteral(summary)),
                NULL
            )
        ON CONFLICT (id) DO UPDATE SET
            last_seen_at = GREATEST(user_error_case.last_seen_at, EXCLUDED.last_seen_at),
            summary = EXCLUDED.summary,
            status = CASE WHEN user_error_case.status = 'resolved' THEN 'monitoring' ELSE user_error_case.status END
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func upsertSecurityIncidentIfNeeded(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard shouldEscalateToSecurityIncident(event) else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let fingerprint = event.payload["error_fingerprint"] ?? event.payload["error_code"] ?? event.name
        let incidentID = stableUUID(namespace: "security-incident", value: fingerprint)
        let severity = event.payload["severity"] ?? "error"
        let summary = event.payload["message"] ?? event.payload["error_code"] ?? event.name
        let insert = """
        INSERT INTO security_incident
            (id, created_at, incident_type, severity, status, primary_user_id, linked_audit_log_id, linked_error_fingerprint, summary, details_json, resolved_at)
        VALUES
            (
                \(sqlLiteral(incidentID.uuidString))::uuid,
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.payload["error_category"] ?? "security")),
                \(sqlLiteral(severity)),
                'open',
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                NULL,
                \(sqlLiteral(fingerprint)),
                \(sqlLiteral(summary)),
                \(jsonColumnLiteral(compactPayloadJSON(event.payload))),
                NULL
            )
        ON CONFLICT (id) DO UPDATE SET
            severity = EXCLUDED.severity,
            status = CASE WHEN security_incident.status = 'resolved' THEN 'monitoring' ELSE security_incident.status END,
            summary = EXCLUDED.summary,
            details_json = EXCLUDED.details_json
        """
        try await sqlDatabase.raw(insert).run()

        let timelineInsert = """
        INSERT INTO incident_timeline_event
            (id, incident_id, event_at, event_type, actor, details_json)
        VALUES
            (
                \(sqlLiteral(stableUUID(namespace: "incident-timeline", value: "\(incidentID.uuidString):\(event.id.uuidString)").uuidString))::uuid,
                \(sqlLiteral(incidentID.uuidString))::uuid,
                \(sqlLiteral(event.occurredAt)),
                'error_observed',
                \(sqlLiteral(event.payload["runtime"] ?? event.payload["source"] ?? "telemetry")),
                \(jsonColumnLiteral(compactPayloadJSON([
                    "event_id": event.id.uuidString,
                    "error_code": event.payload["error_code"] ?? event.name,
                    "severity": severity,
                    "fingerprint": fingerprint
                ])))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw(timelineInsert).run()
    }

    private func persistErrorOccurrenceContextIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let breadcrumbJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["breadcrumbs_json"])
        let requestContextJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["request_context_json"])
        let deviceContextJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["device_context_json"])
        let featureFlagContextJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["feature_flags_json"])
        let localStateSnapshotJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["local_state_snapshot_json"])
        let stacktrace = event.payload["stacktrace_sanitized"] ?? event.payload["stacktrace"] ?? event.payload["stack_top"] ?? event.payload["top_frame"]

        guard breadcrumbJSON != nil
            || requestContextJSON != nil
            || deviceContextJSON != nil
            || featureFlagContextJSON != nil
            || localStateSnapshotJSON != nil
            || stacktrace != nil else {
            return
        }

        let insert = """
        INSERT INTO error_occurrence_context
            (id, error_event_id, breadcrumb_json, request_context_json, device_context_json, feature_flag_context_json, stacktrace_sanitized, local_state_snapshot_json)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(jsonColumnLiteral(breadcrumbJSON)),
                \(jsonColumnLiteral(requestContextJSON)),
                \(jsonColumnLiteral(deviceContextJSON)),
                \(jsonColumnLiteral(featureFlagContextJSON)),
                \(nullableLiteral(stacktrace)),
                \(jsonColumnLiteral(localStateSnapshotJSON))
            )
        ON CONFLICT (error_event_id) DO UPDATE SET
            breadcrumb_json = EXCLUDED.breadcrumb_json,
            request_context_json = EXCLUDED.request_context_json,
            device_context_json = EXCLUDED.device_context_json,
            feature_flag_context_json = EXCLUDED.feature_flag_context_json,
            stacktrace_sanitized = EXCLUDED.stacktrace_sanitized,
            local_state_snapshot_json = EXCLUDED.local_state_snapshot_json
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func persistClientDiagnosticSnapshotIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard TelemetryIngressSupport.isClientDiagnosticSnapshot(event) else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let snapshotID = UUID()
        let featureFlagsJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["feature_flags_json"])
        let snapshotJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["snapshot_json"])
        let capturedAt = parseDate(event.payload["captured_at"]) ?? event.occurredAt
        let insert = """
        INSERT INTO client_diagnostic_snapshot
            (id, user_id, session_id, device_id, captured_at, app_version, build_number, os_version, network_type, battery_state, thermal_state, memory_warning_count, offline_queue_depth, feature_flags_json, snapshot_json)
        VALUES
            (
                \(sqlLiteral(snapshotID.uuidString))::uuid,
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(nullableLiteral(event.payload["session_id"])),
                \(sqlLiteral(event.payload["device_id"] ?? event.payload["installation_id"] ?? "unknown-device")),
                \(sqlLiteral(capturedAt)),
                \(nullableLiteral(event.payload["app_version"])),
                \(nullableLiteral(event.payload["build_number"])),
                \(nullableLiteral(event.payload["os_version"])),
                \(nullableLiteral(event.payload["network_type"])),
                \(nullableLiteral(event.payload["battery_state"])),
                \(nullableLiteral(event.payload["thermal_state"])),
                \(intLiteral(event.payload["memory_warning_count"] ?? "0")),
                \(intLiteral(event.payload["offline_queue_depth"] ?? "0")),
                \(jsonColumnLiteral(featureFlagsJSON)),
                \(jsonColumnLiteral(snapshotJSON))
            )
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func catalogVersionStatus(for clientCatalogVersion: String?) -> TelemetryCatalogVersionStatus {
        TelemetryCatalogVersionStatus.classify(
            clientCatalogVersion: clientCatalogVersion,
            serverCatalogVersion: TelemetryCatalog.catalogVersion
        )
    }

    private func windowStartDate(for windowHours: Int?) throws -> Date? {
        guard let windowHours else { return nil }
        guard windowHours > 0 else {
            throw Abort(.badRequest, reason: "windowHours must be greater than zero")
        }
        return Date().addingTimeInterval(-Double(windowHours) * 3600)
    }

    private func parseDate(_ value: String?) -> Date? {
        guard let value, value.isEmpty == false else { return nil }

        let iso8601Formatter = ISO8601DateFormatter()
        iso8601Formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso8601Formatter.date(from: value) {
            return date
        }

        let fallbackFormatter = ISO8601DateFormatter()
        fallbackFormatter.formatOptions = [.withInternetDateTime]
        return fallbackFormatter.date(from: value)
    }

    private func jsonColumnLiteral(_ jsonString: String?) -> String {
        guard let jsonString else {
            return "NULL"
        }
        return "\(sqlLiteral(jsonString))::jsonb"
    }

    private func nullableIntLiteral(_ value: String?) -> String {
        guard let value, let intValue = Int(value) else {
            return "NULL"
        }
        return String(intValue)
    }

    private func intLiteral(_ value: String) -> String {
        String(Int(value) ?? 0)
    }

    private func nullableDoubleLiteral(_ value: String?) -> String {
        guard let value, let doubleValue = Double(value) else {
            return "NULL"
        }
        return String(doubleValue)
    }

    private func nullableUUIDLiteral(_ value: String?) -> String {
        guard let value, UUID(uuidString: value) != nil else {
            return "NULL"
        }
        return "\(sqlLiteral(value))::uuid"
    }

    private func nullableDateLiteral(_ value: Date?) -> String {
        guard let value else {
            return "NULL"
        }
        return sqlLiteral(value)
    }

    private func boolLiteral(_ value: Bool) -> String {
        value ? "true" : "false"
    }

    private func shouldEscalateToSecurityIncident(_ event: IncomingTelemetryEvent) -> Bool {
        let category = event.payload["error_category"]?.lowercased() ?? ""
        let code = event.payload["error_code"]?.lowercased() ?? ""
        let message = event.payload["message"]?.lowercased() ?? ""
        if category.contains("security") || category.contains("moderation") || category.contains("policy") {
            return true
        }
        if code.contains("blocked") || code.contains("abuse") || code.contains("auth_verification_failed") {
            return true
        }
        return message.contains("blocked") || message.contains("suspicious") || message.contains("abuse")
    }

    private func requestSpanRowID(traceID: String, spanID: String) -> UUID {
        stableUUID(namespace: "request-span", value: "\(traceID):\(spanID)")
    }

    private func releaseBudgetRowID(dayBucket: String, runtime: String, releaseVersion: String) -> UUID {
        stableUUID(namespace: "release-budget", value: "\(dayBucket):\(runtime):\(releaseVersion)")
    }

    private func stableUUID(namespace: String, value: String) -> UUID {
        let data = Data("\(namespace):\(value)".utf8)
        let hash = Array(Insecure.MD5.hash(data: data))
        let bytes: [UInt8] = Array(hash.prefix(16))
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    private func sqlLiteral(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    private func sqlLiteral(_ value: Date) -> String {
        sqlLiteral(ISO8601DateFormatter().string(from: value))
    }

    private func nullableLiteral(_ value: String?) -> String {
        guard let value else { return "NULL" }
        return sqlLiteral(value)
    }

    private func compactPayloadJSON(_ payload: [String: String]) -> String? {
        guard payload.isEmpty == false,
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    private func isoDateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func inferredFeatureArea(for eventName: String) -> String {
        switch eventName.split(separator: ".").first?.lowercased() {
        case "auth", "authentication":
            return "authentication"
        case "feed":
            return "feed"
        case "explore", "search":
            return "explore_search"
        case "messaging", "message":
            return "messaging"
        case "commerce", "purchase", "payment":
            return "commerce"
        case "notification", "notifications":
            return "notifications"
        case "profile", "profiles":
            return "profiles_social_graph"
        default:
            return "platform_core"
        }

        let snapshotID = UUID()
        let featureFlagsJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["feature_flags_json"])
        let snapshotJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["snapshot_json"])
        let capturedAt = parseDate(event.payload["captured_at"]) ?? event.occurredAt
        let insert = """
        INSERT INTO client_diagnostic_snapshot
            (id, user_id, session_id, device_id, captured_at, app_version, build_number, os_version, network_type, battery_state, thermal_state, memory_warning_count, offline_queue_depth, feature_flags_json, snapshot_json)
        VALUES
            (
                \(sqlLiteral(snapshotID.uuidString))::uuid,
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(nullableLiteral(event.payload["session_id"])),
                \(sqlLiteral(event.payload["device_id"] ?? event.payload["installation_id"] ?? "unknown-device")),
                \(sqlLiteral(capturedAt)),
                \(nullableLiteral(event.payload["app_version"])),
                \(nullableLiteral(event.payload["build_number"])),
                \(nullableLiteral(event.payload["os_version"])),
                \(nullableLiteral(event.payload["network_type"])),
                \(nullableLiteral(event.payload["battery_state"])),
                \(nullableLiteral(event.payload["thermal_state"])),
                \(intLiteral(event.payload["memory_warning_count"] ?? "0")),
                \(intLiteral(event.payload["offline_queue_depth"] ?? "0")),
                \(jsonColumnLiteral(featureFlagsJSON)),
                \(jsonColumnLiteral(snapshotJSON))
            )
        """
        try await sqlDatabase.raw(insert).run()
    }

    private func catalogVersionStatus(for clientCatalogVersion: String?) -> TelemetryCatalogVersionStatus {
        TelemetryCatalogVersionStatus.classify(
            clientCatalogVersion: clientCatalogVersion,
            serverCatalogVersion: TelemetryCatalog.catalogVersion
        )
    }

    private func windowStartDate(for windowHours: Int?) throws -> Date? {
        guard let windowHours else { return nil }
        guard windowHours > 0 else {
            throw Abort(.badRequest, reason: "windowHours must be greater than zero")
        }
        return Date().addingTimeInterval(-Double(windowHours) * 3600)
    }

    private func parseDate(_ value: String?) -> Date? {
        guard let value, value.isEmpty == false else { return nil }

        let iso8601Formatter = ISO8601DateFormatter()
        iso8601Formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso8601Formatter.date(from: value) {
            return date
        }

        let fallbackFormatter = ISO8601DateFormatter()
        fallbackFormatter.formatOptions = [.withInternetDateTime]
        return fallbackFormatter.date(from: value)
    }

    private func jsonColumnLiteral(_ jsonString: String?) -> String {
        guard let jsonString else {
            return "NULL"
        }
        return "\(sqlLiteral(jsonString))::jsonb"
    }

    private func nullableIntLiteral(_ value: String?) -> String {
        guard let value, let intValue = Int(value) else {
            return "NULL"
        }
        return String(intValue)
    }

    private func intLiteral(_ value: String) -> String {
        String(Int(value) ?? 0)
    }

    private func nullableDoubleLiteral(_ value: String?) -> String {
        guard let value, let doubleValue = Double(value) else {
            return "NULL"
        }
        return String(doubleValue)
    }

    private func nullableUUIDLiteral(_ value: String?) -> String {
        guard let value, UUID(uuidString: value) != nil else {
            return "NULL"
        }
        return "\(sqlLiteral(value))::uuid"
    }

    private func nullableDateLiteral(_ value: Date?) -> String {
        guard let value else {
            return "NULL"
        }
        return sqlLiteral(value)
    }

    private func boolLiteral(_ value: Bool) -> String {
        value ? "true" : "false"
    }

    private func sqlLiteral(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    private func sqlLiteral(_ value: Date) -> String {
        sqlLiteral(ISO8601DateFormatter().string(from: value))
    }

    private func nullableLiteral(_ value: String?) -> String {
        guard let value else { return "NULL" }
        return sqlLiteral(value)
    }

    private func compactPayloadJSON(_ payload: [String: String]) -> String? {
        guard payload.isEmpty == false,
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    private func isoDateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func inferredFeatureArea(for eventName: String) -> String {
        switch eventName.split(separator: ".").first?.lowercased() {
        case "auth", "authentication":
            return "authentication"
        case "feed":
            return "feed"
        case "explore", "search":
            return "explore_search"
        case "messaging", "message":
            return "messaging"
        case "commerce", "purchase", "payment":
            return "commerce"
        case "notification", "notifications":
            return "notifications"
        case "profile", "profiles":
            return "profiles_social_graph"
        default:
            return "platform_core"
        }
        return Date().addingTimeInterval(-Double(windowHours) * 3600)
    }

    private func parseDate(_ value: String?) -> Date? {
        guard let value, value.isEmpty == false else { return nil }

        let iso8601Formatter = ISO8601DateFormatter()
        iso8601Formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso8601Formatter.date(from: value) {
            return date
        }

        let fallbackFormatter = ISO8601DateFormatter()
        fallbackFormatter.formatOptions = [.withInternetDateTime]
        return fallbackFormatter.date(from: value)
    }

    private func jsonColumnLiteral(_ jsonString: String?) -> String {
        guard let jsonString else {
            return "NULL"
        }
        return "\(sqlLiteral(jsonString))::jsonb"
    }

    private func nullableIntLiteral(_ value: String?) -> String {
        guard let value, let intValue = Int(value) else {
            return "NULL"
        }
        return String(intValue)
    }

    private func sqlLiteral(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    private func sqlLiteral(_ value: Date) -> String {
        sqlLiteral(ISO8601DateFormatter().string(from: value))
    }

    private func nullableLiteral(_ value: String?) -> String {
        guard let value else { return "NULL" }
        return sqlLiteral(value)
    }
}
