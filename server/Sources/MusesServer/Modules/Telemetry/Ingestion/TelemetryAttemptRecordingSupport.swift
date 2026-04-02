import Foundation
import Vapor

struct TelemetryAttemptContext: Sendable {
    let eventID: UUID?
    let sourceRuntime: String
    let clientCatalogVersion: String?
    let payloadSizeBytes: Int
    let errorCode: String?
}

struct TelemetryAttemptRecorder {
    private let pipeline: TelemetryIngestionPipeline

    init(pipeline: TelemetryIngestionPipeline) {
        self.pipeline = pipeline
    }

    func recordAccepted(on app: Application, context: TelemetryAttemptContext) async {
        await record(
            on: app,
            context: context,
            metadata: .accepted(errorCode: context.errorCode)
        )
    }

    func recordValidationFailure(
        on app: Application,
        context: TelemetryAttemptContext,
        httpStatus: Int,
        validationResult: String,
        retryable: Bool,
        errorCode: String? = nil
    ) async {
        await record(
            on: app,
            context: context,
            metadata: .validationFailure(
                httpStatus: httpStatus,
                validationResult: validationResult,
                retryable: retryable,
                errorCode: errorCode ?? context.errorCode
            )
        )
    }

    func recordIngestionWriteFailure(on app: Application, context: TelemetryAttemptContext) async {
        await record(
            on: app,
            context: context,
            metadata: .ingestionWriteFailure(errorCode: context.errorCode)
        )
    }

    private func record(
        on app: Application,
        context: TelemetryAttemptContext,
        metadata: TelemetryIngestionPipeline.AttemptMetadata
    ) async {
        await pipeline.recordAttempt(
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

    private func catalogVersionStatus(for clientCatalogVersion: String?) -> TelemetryCatalogVersionStatus {
        TelemetryCatalogVersionStatus.classify(
            clientCatalogVersion: clientCatalogVersion,
            serverCatalogVersion: TelemetryCatalog.catalogVersion
        )
    }
}

extension TelemetryIngestionPipeline.AttemptMetadata {
    static func accepted(errorCode: String?) -> TelemetryIngestionPipeline.AttemptMetadata {
        TelemetryIngestionPipeline.AttemptMetadata(
            httpStatus: Int(HTTPResponseStatus.accepted.code),
            validationResult: TelemetryValidationResultCode.accepted,
            errorCode: errorCode,
            retryable: false
        )
    }

    static func validationFailure(
        httpStatus: Int,
        validationResult: String,
        retryable: Bool,
        errorCode: String?
    ) -> TelemetryIngestionPipeline.AttemptMetadata {
        TelemetryIngestionPipeline.AttemptMetadata(
            httpStatus: httpStatus,
            validationResult: validationResult,
            errorCode: errorCode,
            retryable: retryable
        )
    }

    static func ingestionWriteFailure(errorCode: String?) -> TelemetryIngestionPipeline.AttemptMetadata {
        TelemetryIngestionPipeline.AttemptMetadata(
            httpStatus: Int(HTTPResponseStatus.internalServerError.code),
            validationResult: TelemetryValidationResultCode.failedIngestionWrite,
            errorCode: errorCode,
            retryable: true
        )
    }
}

enum TelemetryAttemptContextFactory {
    static func makeEventContext(
        event: IncomingTelemetryEvent,
        fallback: String,
        errorCode: String? = nil
    ) -> TelemetryAttemptContext {
        TelemetryAttemptContext(
            eventID: event.id,
            sourceRuntime: TelemetryIngressSupport.runtimeValue(for: event, fallback: fallback),
            clientCatalogVersion: event.payload["catalog_version"],
            payloadSizeBytes: TelemetryPayloadSizing.payloadSizeBytes(for: event),
            errorCode: errorCode
        )
    }

    static func makePerformanceMetricContext(
        metric: PerformanceMetric,
        payload: [String: String],
        eventID: UUID? = nil
    ) -> TelemetryAttemptContext {
        TelemetryAttemptContext(
            eventID: eventID,
            sourceRuntime: TelemetryIngressSupport.runtimeValue(
                for: payload,
                explicitSourceRuntime: nil,
                fallback: "performance"
            ),
            clientCatalogVersion: payload["catalog_version"],
            payloadSizeBytes: TelemetryPayloadSizing.payloadSizeBytes(for: metric),
            errorCode: nil
        )
    }
}

enum TelemetryPayloadSizing {
    static func payloadSizeBytes<T: Encodable>(for value: T) -> Int {
        (try? JSONEncoder().encode(value).count) ?? 0
    }
}

struct TelemetryEventIngestionRequest: Sendable {
    let event: IncomingTelemetryEvent
    let analyticsEvent: AnalyticsEvent
    let attemptContext: TelemetryAttemptContext
}

struct TelemetryMetricIngestionRequest: Sendable {
    let metric: PerformanceMetric
    let payload: [String: String]
    let analyticsEvent: AnalyticsEvent
    let rejectedAttemptContext: TelemetryAttemptContext

    func acceptedAttemptContext(eventID: UUID) -> TelemetryAttemptContext {
        TelemetryAttemptContextFactory.makePerformanceMetricContext(
            metric: metric,
            payload: payload,
            eventID: eventID
        )
    }
}

enum TelemetryIngestionRequestFactory {
    static func makeEventIngestionRequest(event: IncomingTelemetryEvent) -> TelemetryEventIngestionRequest {
        makeEventIngestionRequest(event: event, fallback: "event")
    }

    static func makeErrorIngestionRequest(
        event: IncomingTelemetryEvent,
        pipeline: TelemetryIngestionPipeline
    ) -> TelemetryEventIngestionRequest {
        let enrichedEvent = pipeline.enrichError(event)
        return makeEventIngestionRequest(
            event: enrichedEvent,
            fallback: "error",
            errorCode: enrichedEvent.payload["error_code"],
            kind: "error"
        )
    }

    static func makeMetricIngestionRequest(metric: PerformanceMetric) -> TelemetryMetricIngestionRequest {
        let payload = metric.payload.merging(["duration_ms": String(metric.durationMs)]) { _, new in new }
        let analyticsEvent = AnalyticsEvent(
            id: UUID(),
            name: metric.name,
            occurredAt: Date(),
            context: LogContext(category: .telemetry, source: "performance"),
            payload: payload
        )

        let rejectedAttemptContext = TelemetryAttemptContextFactory.makePerformanceMetricContext(
            metric: metric,
            payload: payload
        )

        return TelemetryMetricIngestionRequest(
            metric: metric,
            payload: payload,
            analyticsEvent: analyticsEvent,
            rejectedAttemptContext: rejectedAttemptContext
        )
    }

    private static func makeEventIngestionRequest(
        event: IncomingTelemetryEvent,
        fallback: String,
        errorCode: String? = nil,
        kind: String = "event"
    ) -> TelemetryEventIngestionRequest {
        let attemptContext = TelemetryAttemptContextFactory.makeEventContext(
            event: event,
            fallback: fallback,
            errorCode: errorCode
        )
        return TelemetryEventIngestionRequest(
            event: event,
            analyticsEvent: TelemetryIngressSupport.makeAnalyticsEvent(from: event, kind: kind),
            attemptContext: attemptContext
        )
    }
}
