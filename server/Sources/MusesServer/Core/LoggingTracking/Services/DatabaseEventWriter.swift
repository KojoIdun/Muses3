import Fluent
import Foundation

struct DatabaseEventWriter: EventWriter {
    let database: any Database

    func write(_ event: AnalyticsEvent) async throws {
        let payloadJSON = try ObservabilityJSONCoder.encode(event.payload)
        let record = TelemetryEventRecord(
            id: event.id,
            eventName: event.name,
            eventFamily: "analytics",
            sourceRuntime: event.context.source ?? "server_api",
            sourceComponent: event.context.workerName ?? event.context.route,
            schemaVersion: 1,
            occurredAtClient: event.occurredAt,
            receivedAtServer: Date(),
            processedAt: Date(),
            userID: event.context.actorID,
            anonymousID: nil,
            sessionID: nil,
            deviceID: nil,
            requestID: event.context.requestID,
            traceID: event.context.traceID,
            spanID: nil,
            featureArea: event.context.category.rawValue,
            screenOrRoute: event.context.route,
            privacyClass: "internal",
            samplingRate: 1,
            dedupeKey: nil,
            payloadJSON: payloadJSON,
            redactedPayloadJSON: payloadJSON,
            ingestionStatus: "processed",
            dropReason: nil
        )

        try await record.create(on: database)
    }
}
