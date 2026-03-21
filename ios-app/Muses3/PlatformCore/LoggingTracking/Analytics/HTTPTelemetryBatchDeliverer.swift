import Foundation

public nonisolated struct HTTPTelemetryBatchDeliverer: TelemetryBatchDelivering {
    private let session: URLSession
    private let baseURL: URL
    private let encoder: JSONEncoder

    public init(
        session: URLSession = .shared,
        baseURL: URL = URL(string: "http://10.0.0.219:8080")!,
        encoder: JSONEncoder = JSONEncoder()
    ) {
        self.session = session
        self.baseURL = baseURL
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder
    }

    public func deliver(_ batch: [PersistedTelemetryEnvelope]) async throws -> TelemetryBatchDeliveryResult {
        var deliveredIDs: [UUID] = []
        var failedIDsByReason: [UUID: String] = [:]

        for envelope in batch {
            do {
                try await deliverSingle(envelope)
                deliveredIDs.append(envelope.id)
            } catch {
                failedIDsByReason[envelope.id] = String(describing: error)
            }
        }

        return TelemetryBatchDeliveryResult(
            deliveredIDs: deliveredIDs,
            failedIDsByReason: failedIDsByReason
        )
    }

    private func deliverSingle(_ envelope: PersistedTelemetryEnvelope) async throws {
        let payload = TelemetryRequestBody(telemetry: envelope.telemetry)
        var request = URLRequest(url: baseURL.appendingPathComponent("telemetry/events"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let requestID = payload.requestID {
            request.setValue(requestID, forHTTPHeaderField: "X-Request-ID")
        }
        if let traceID = payload.traceID {
            request.setValue(traceID, forHTTPHeaderField: "X-Trace-ID")
        }
        request.httpBody = try encoder.encode(payload)

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw HTTPDeliveryError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw HTTPDeliveryError.unsuccessfulStatus(httpResponse.statusCode)
        }
    }
}

private nonisolated struct TelemetryRequestBody: Encodable {
    let id: UUID
    let name: String
    let occurredAt: Date
    let payload: [String: String]
    let requestID: String?
    let traceID: String?
    let actorID: UUID?

    init(telemetry: TelemetryEventEnvelope) {
        id = telemetry.eventId
        name = telemetry.eventName
        occurredAt = telemetry.occurredAt
        payload = telemetry.metadata.merging([
            "feature_area": telemetry.featureArea.rawValue,
            "privacy_class": telemetry.privacyClassification.rawValue,
            "severity": telemetry.severity.rawValue
        ]) { _, new in new }
        requestID = telemetry.correlation.requestId
        traceID = telemetry.correlation.traceId
        actorID = telemetry.correlation.userId.flatMap(UUID.init(uuidString:))
    }
}

private enum HTTPDeliveryError: Error {
    case invalidResponse
    case unsuccessfulStatus(Int)
}
