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
        try await req.application.telemetryService.ingest(TelemetryEvent(id: event.id, name: event.name, kind: "error", occurredAt: event.occurredAt, payload: event.payload, requestID: event.requestID, traceID: event.traceID, actorID: event.actorID), correlation: req.correlationContext)
        return .accepted
    }

    func ingestPerformance(req: Request) async throws -> HTTPStatus {
        let metric = try req.content.decode(PerformanceMetric.self)
        try await req.application.telemetryService.ingest(TelemetryEvent(id: UUID(), name: metric.name, kind: "performance", occurredAt: Date(), payload: metric.payload.merging(["duration_ms": String(metric.durationMs)]) { _, new in new }, requestID: nil, traceID: nil, actorID: nil), correlation: req.correlationContext)
        return .accepted
    }
}
