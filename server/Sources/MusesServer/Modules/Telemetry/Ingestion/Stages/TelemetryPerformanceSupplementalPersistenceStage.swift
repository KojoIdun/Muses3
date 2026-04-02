import Foundation
import SQLKit
import Vapor

struct TelemetryPerformanceSupplementalPersistenceStage {
    struct PersistRequest: Sendable {
        let metric: PerformanceMetric
        let eventID: UUID
        let occurredAt: Date
    }

    func persistPerformanceSupplements(
        _ request: PersistRequest,
        on app: Application
    ) async throws {
        try await persistPerformanceMetric(request.metric, eventID: request.eventID, occurredAt: request.occurredAt, on: app)
        try await persistRequestSpanIfPresent(for: request.metric.payload, occurredAt: request.occurredAt, on: app)
    }

    private func persistPerformanceMetric(
        _ metric: PerformanceMetric,
        eventID: UUID,
        occurredAt: Date,
        on app: Application
    ) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let dimensionsJSON = TelemetryIngestionSQLSupport.compactPayloadJSON(metric.payload)
        let sourceRuntime = TelemetryIngressSupport.runtimeValue(
            for: metric.payload,
            explicitSourceRuntime: nil,
            fallback: "performance"
        )
        let insert = """
        INSERT INTO performance_metric_stream
            (id, metric_name, source_runtime, occurred_at, user_id, session_id, request_id, trace_id, metric_value, metric_unit, feature_area, dimensions_json)
        VALUES
            (
                \(TelemetryIngestionSQLSupport.sqlLiteral(eventID.uuidString))::uuid,
                \(TelemetryIngestionSQLSupport.sqlLiteral(metric.name)),
                \(TelemetryIngestionSQLSupport.sqlLiteral(sourceRuntime)),
                \(TelemetryIngestionSQLSupport.sqlLiteral(occurredAt)),
                \(TelemetryIngestionSQLSupport.nullableUUIDLiteral(metric.payload["user_id"])),
                \(TelemetryIngestionSQLSupport.nullableLiteral(metric.payload["session_id"])),
                \(TelemetryIngestionSQLSupport.nullableLiteral(metric.payload["request_id"])),
                \(TelemetryIngestionSQLSupport.nullableLiteral(metric.payload["trace_id"])),
                \(Double(metric.durationMs)),
                'milliseconds',
                \(TelemetryIngestionSQLSupport.sqlLiteral(
                    metric.payload["feature_area"] ?? TelemetryIngestionSQLSupport.inferredFeatureArea(for: metric.name)
                )),
                \(TelemetryIngestionSQLSupport.jsonColumnLiteral(dimensionsJSON))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistRequestSpanIfPresent(
        for payload: [String: String],
        occurredAt: Date,
        on app: Application
    ) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase,
              let envelope = TelemetryIngestionSQLSupport.requestSpanEnvelope(
                  from: payload,
                  occurredAt: occurredAt
              ) else {
            return
        }

        let insert = """
        INSERT INTO request_span
            (id, trace_id, span_id, parent_span_id, span_type, name, started_at, ended_at, duration_ms, status, metadata_json)
        VALUES
            (
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.rowID.uuidString))::uuid,
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.traceID)),
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.spanID)),
                \(TelemetryIngestionSQLSupport.nullableLiteral(envelope.parentSpanID)),
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.spanType)),
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.name)),
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.startedAt)),
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.endedAt)),
                \(envelope.durationMs),
                \(TelemetryIngestionSQLSupport.sqlLiteral(envelope.status)),
                \(TelemetryIngestionSQLSupport.jsonColumnLiteral(envelope.metadataJSON))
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
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }
}
