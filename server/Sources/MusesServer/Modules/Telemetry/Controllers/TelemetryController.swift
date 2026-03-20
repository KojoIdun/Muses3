import Vapor

struct TelemetryController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let telemetry = routes.grouped("telemetry")
        telemetry.post("events", use: ingestEvent)
        telemetry.post("errors", use: ingestError)
        telemetry.post("performance", use: ingestPerformance)
    }

    func ingestEvent(req: Request) async throws -> HTTPStatus {
        let event = try req.content.decode(TelemetryEvent.self)
        try await req.application.telemetryService.ingest(TelemetryEvent(id: event.id, name: event.name, kind: "event", occurredAt: event.occurredAt, payload: event.payload, requestID: event.requestID, traceID: event.traceID, actorID: event.actorID), correlation: req.correlationContext)
        return .accepted
    }

    func ingestError(req: Request) async throws -> HTTPStatus {
        let event = try req.content.decode(TelemetryEvent.self)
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

        try await req.application.telemetryService.ingest(
            TelemetryEvent(
                id: event.id,
                name: event.name,
                kind: "error",
                occurredAt: event.occurredAt,
                payload: enrichedPayload,
                requestID: event.requestID,
                traceID: event.traceID,
                actorID: event.actorID
            ),
            correlation: req.correlationContext
        )
        return .accepted
    }

    func ingestPerformance(req: Request) async throws -> HTTPStatus {
        let metric = try req.content.decode(PerformanceMetric.self)
        try await req.application.telemetryService.ingest(TelemetryEvent(id: UUID(), name: metric.name, kind: "performance", occurredAt: Date(), payload: metric.payload.merging(["duration_ms": String(metric.durationMs)]) { _, new in new }, requestID: nil, traceID: nil, actorID: nil), correlation: req.correlationContext)
        return .accepted
    }

    private func inferredRuntime(for event: TelemetryEvent) -> String {
        if let source = event.payload["source"]?.lowercased() {
            if source.contains("worker") { return "worker" }
            if source.contains("ios") || source.contains("mobile") { return "ios" }
        }
        if event.name.lowercased().contains("crash") { return "ios" }
        return "api"
    }

    private func fingerprint(for event: TelemetryEvent, runtime: String) -> String {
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

}
