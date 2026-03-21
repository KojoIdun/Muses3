import Foundation
import Vapor

private struct IncomingTelemetryEvent: Content {
    let id: UUID
    let name: String
    let occurredAt: Date
    let payload: [String: String]
    let requestID: String?
    let traceID: String?
    let actorID: UUID?
}

struct TelemetryController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let telemetry = routes.grouped("telemetry")
        telemetry.post("events", use: ingestEvent)
        telemetry.post("errors", use: ingestError)
        telemetry.post("performance", use: ingestPerformance)
    }

    func ingestEvent(req: Request) async throws -> HTTPStatus {
        let event = try req.content.decode(IncomingTelemetryEvent.self)
        guard TelemetryCatalog.contains(eventName: event.name) else {
            await recordAttempt(
                on: req.application,
                eventID: event.id,
                sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "event",
                httpStatus: Int(HTTPResponseStatus.unprocessableEntity.code),
                validationResult: "rejected_uncataloged_event_name",
                errorCode: nil,
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: event)
            )
            throw Abort(.unprocessableEntity, reason: "Uncataloged telemetry event: \(event.name)")
        }
        try await req.application.telemetryService.ingest(makeAnalyticsEvent(from: event, kind: "event"))
        await recordAttempt(
            on: req.application,
            eventID: event.id,
            sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "event",
            httpStatus: Int(HTTPResponseStatus.accepted.code),
            validationResult: "accepted",
            errorCode: nil,
            retryable: false,
            payloadSizeBytes: payloadSizeBytes(for: event)
        )
        return .accepted
    }

    func ingestError(req: Request) async throws -> HTTPStatus {
        let event = try req.content.decode(IncomingTelemetryEvent.self)
        guard TelemetryCatalog.contains(eventName: event.name) else {
            await recordAttempt(
                on: req.application,
                eventID: event.id,
                sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "error",
                httpStatus: Int(HTTPResponseStatus.unprocessableEntity.code),
                validationResult: "rejected_uncataloged_event_name",
                errorCode: event.payload["error_code"],
                retryable: false,
                payloadSizeBytes: payloadSizeBytes(for: event)
            )
            throw Abort(.unprocessableEntity, reason: "Uncataloged telemetry event: \(event.name)")
        }
        if let errorCode = event.payload["error_code"] {
            guard TelemetryCatalog.contains(errorCode: errorCode) else {
                await recordAttempt(
                    on: req.application,
                    eventID: event.id,
                    sourceRuntime: event.payload["runtime"] ?? event.payload["source"] ?? "error",
                    httpStatus: Int(HTTPResponseStatus.unprocessableEntity.code),
                    validationResult: "rejected_uncataloged_error_code",
                    errorCode: errorCode,
                    retryable: false,
                    payloadSizeBytes: payloadSizeBytes(for: event)
                )
                throw Abort(.unprocessableEntity, reason: "Uncataloged telemetry error code: \(errorCode)")
            }
        }
        let runtime = event.payload["runtime"] ?? inferredRuntime(for: event)
        let fingerprint = fingerprint(for: event, runtime: runtime)
        let ownership = TriageFingerprinting.ownership(
            for: event.payload["error_code"] ?? event.name,
            runtime: runtime,
            featureArea: event.payload["feature_area"]
        )
        let enrichedPayload = event.payload.merging([
            "runtime": runtime,
            "error_fingerprint": fingerprint,
            "runbook_owner": ownership.runbookOwner,
            "owning_team": ownership.owningTeam,
            "runbook_url": ownership.runbookURL
        ]) { _, new in new }

        let enrichedEvent = IncomingTelemetryEvent(
            id: event.id,
            name: event.name,
            occurredAt: event.occurredAt,
            payload: enrichedPayload,
            requestID: event.requestID,
            traceID: event.traceID,
            actorID: event.actorID
        )

        try await req.application.telemetryService.ingest(makeAnalyticsEvent(from: enrichedEvent, kind: "error"))
        await recordAttempt(
            on: req.application,
            eventID: enrichedEvent.id,
            sourceRuntime: enrichedPayload["runtime"] ?? enrichedPayload["source"] ?? "error",
            httpStatus: Int(HTTPResponseStatus.accepted.code),
            validationResult: "accepted",
            errorCode: enrichedPayload["error_code"],
            retryable: false,
            payloadSizeBytes: payloadSizeBytes(for: enrichedEvent)
        )
        return .accepted
    }

    func ingestPerformance(req: Request) async throws -> HTTPStatus {
        let metric = try req.content.decode(PerformanceMetric.self)
        guard TelemetryCatalog.contains(eventName: metric.name) else {
            await recordAttempt(
                on: req.application,
                eventID: nil,
                sourceRuntime: metric.payload["runtime"] ?? metric.payload["source"] ?? "performance",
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
        await recordAttempt(
            on: req.application,
            eventID: event.id,
            sourceRuntime: payload["runtime"] ?? payload["source"] ?? "performance",
            httpStatus: Int(HTTPResponseStatus.accepted.code),
            validationResult: "accepted",
            errorCode: nil,
            retryable: false,
            payloadSizeBytes: payloadSizeBytes(for: metric)
        )
        return .accepted
    }

    private func makeAnalyticsEvent(from event: IncomingTelemetryEvent, kind: String) -> AnalyticsEvent {
        var payload = event.payload
        payload["kind"] = kind

        return AnalyticsEvent(
            id: event.id,
            name: event.name,
            occurredAt: event.occurredAt,
            context: LogContext(
                requestID: event.requestID,
                traceID: event.traceID,
                actorID: event.actorID,
                route: payload["route"] ?? payload["screen_or_route"],
                workerName: payload["worker_name"] ?? payload["job_name"],
                category: .telemetry,
                source: payload["runtime"] ?? payload["source"] ?? kind,
                metadata: payload
            ),
            payload: payload
        )
    }

    private func inferredRuntime(for event: IncomingTelemetryEvent) -> String {
        if let source = event.payload["source"]?.lowercased() {
            if source.contains("worker") { return "worker" }
            if source.contains("ios") || source.contains("mobile") { return "ios" }
        }
        if event.name.lowercased().contains("crash") { return "ios" }
        return "api"
    }

    private func fingerprint(for event: IncomingTelemetryEvent, runtime: String) -> String {
        switch runtime {
        case "worker":
            return TriageFingerprinting.workerFailureFingerprint(
                name: event.payload["worker_name"] ?? event.payload["job_name"],
                errorCode: event.payload["error_code"],
                operation: event.payload["operation"] ?? event.name,
                message: event.payload["message"]
            )
        case "dependency":
            return TriageFingerprinting.dependencyFailureFingerprint(
                dependency: event.payload["dependency"] ?? event.payload["dependency_name"],
                operation: event.payload["operation"] ?? event.name,
                errorCode: event.payload["error_code"],
                status: event.payload["status"] ?? event.payload["http_status"],
                message: event.payload["message"]
            )
        case "ios":
            return TriageFingerprinting.crashReportFingerprint(
                exceptionType: event.payload["exception_type"] ?? event.payload["crash_type"],
                signalName: event.payload["signal_name"],
                appVersion: event.payload["app_version"],
                topFrame: event.payload["top_frame"] ?? event.payload["stack_top"]
            )
        default:
            return TriageFingerprinting.fingerprint(
                runtime: runtime,
                family: "api_error",
                components: [
                    event.payload["error_category"],
                    event.payload["error_code"] ?? event.name,
                    event.payload["route"] ?? event.payload["screen_or_route"],
                    TriageFingerprinting.normalizeMessage(event.payload["message"])
                ]
            )
        }
    }

    private func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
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

    private func payloadSizeBytes(for metric: PerformanceMetric) -> Int {
        (try? JSONEncoder().encode(metric).count) ?? 0
    }
}
