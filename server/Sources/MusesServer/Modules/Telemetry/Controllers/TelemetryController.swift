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

struct TelemetryController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let telemetry = routes.grouped("telemetry")
        telemetry.get("catalog", use: catalog)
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
        catalogVersionStatus: String,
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

    private func payloadSizeBytes(for metric: PerformanceMetric) -> Int {
        (try? JSONEncoder().encode(metric).count) ?? 0
    }

    private func catalogVersionStatus(for clientCatalogVersion: String?) -> String {
        guard let clientCatalogVersion, clientCatalogVersion.isEmpty == false else {
            return "missing"
        }
        return clientCatalogVersion == TelemetryCatalog.catalogVersion ? "matched" : "mismatched"
    }

    private func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        serverCatalogVersion: String,
        catalogVersionStatus: String,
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

    private func payloadSizeBytes(for metric: PerformanceMetric) -> Int {
        (try? JSONEncoder().encode(metric).count) ?? 0
    }

    private func catalogVersionStatus(for clientCatalogVersion: String?) -> String {
        guard let clientCatalogVersion, clientCatalogVersion.isEmpty == false else {
            return "missing"
        }
        return clientCatalogVersion == TelemetryCatalog.catalogVersion ? "matched" : "mismatched"
    }

    private func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        catalogVersionStatus: String,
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

    private func payloadSizeBytes(for metric: PerformanceMetric) -> Int {
        (try? JSONEncoder().encode(metric).count) ?? 0
    }

    private func catalogVersionStatus(for clientCatalogVersion: String?) -> String {
        guard let clientCatalogVersion, clientCatalogVersion.isEmpty == false else {
            return "missing"
        }
        return clientCatalogVersion == TelemetryCatalog.catalogVersion ? "matched" : "mismatched"
    }

    private func recordAttempt(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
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
