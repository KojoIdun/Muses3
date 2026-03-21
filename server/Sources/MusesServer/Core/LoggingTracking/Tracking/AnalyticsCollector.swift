<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
struct TelemetryIngestionService: Sendable {
    private let writer: any EventWriter
    private let sampling: SamplingPolicy

    init(writer: any EventWriter, sampling: SamplingPolicy = .init()) {
        self.writer = writer
        self.sampling = sampling
    }

    func ingest(_ event: AnalyticsEvent) async throws {
        guard sampling.shouldKeep(eventNamed: event.name) else { return }
        try await writer.write(event)
=======
import Foundation
import Vapor

struct TelemetryIngestionService: Sendable {
    let writer: any EventWriter
    let logger: any StructuredLogger
    let samplingPolicy: SamplingPolicy
    private let validator = TelemetryEventValidator()
    private let enricher = TelemetryEventEnricher()
    private let deduplicator = TelemetryEventDeduplicator()

    func ingest(_ event: TelemetryEvent, correlation: CorrelationContext) async throws {
        try validator.validate(event)
        guard samplingPolicy.shouldAccept() else { return }
        let enriched = enricher.enrich(event, correlation: correlation)
        guard await deduplicator.shouldWrite(enriched) else { return }
        try await writer.write(enriched)
        logger.log(.info, category: .telemetry, message: "telemetry.ingested", context: LogContext(requestID: correlation.requestID, traceID: correlation.traceID, actorID: correlation.actorID, actorType: correlation.actorType), metadata: ["event": event.name, "kind": event.kind])
    }
}

struct TelemetryEventValidator {
    func validate(_ event: TelemetryEvent) throws {
        guard !event.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AppError(.validation, reason: "Telemetry event name is required.", status: .badRequest)
        }
        guard ["event", "error", "performance"].contains(event.kind) else {
            throw AppError(.validation, reason: "Telemetry event kind is invalid.", status: .badRequest)
        }
    }
}

struct TelemetryEventEnricher {
    func enrich(_ event: TelemetryEvent, correlation: CorrelationContext) -> TelemetryEvent {
        .init(id: event.id ?? UUID(), name: event.name, kind: event.kind, occurredAt: event.occurredAt, payload: event.payload.merging(["source": correlation.source]) { _, new in new }, requestID: event.requestID ?? correlation.requestID, traceID: event.traceID ?? correlation.traceID, actorID: event.actorID ?? correlation.actorID)
    }
}

actor TelemetryEventDeduplicator {
    private var fingerprints: Set<String> = []
    func shouldWrite(_ event: TelemetryEvent) -> Bool {
        let fingerprint = "\(event.kind)|\(event.name)|\(event.occurredAt.timeIntervalSince1970)|\(event.requestID ?? "-")"
        return fingerprints.insert(fingerprint).inserted
>>>>>>> ArchitectureRestructuring
    }
}
