import Foundation

public nonisolated struct HTTPTelemetryBatchDeliverer: TelemetryBatchDelivering {
    private let session: URLSession
    private let baseURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(
        session: URLSession = .shared,
        baseURL: URL = NetworkEnvironment.currentBaseURL,
        encoder: JSONEncoder = JSONEncoder(),
        decoder: JSONDecoder = JSONDecoder()
    ) {
        self.session = session
        self.baseURL = baseURL
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public func deliver(_ batch: [PersistedTelemetryEnvelope]) async throws -> TelemetryBatchDeliveryResult {
        guard batch.isEmpty == false else {
            return TelemetryBatchDeliveryResult()
        }

        let payload = TelemetryBatchRequestBody(events: batch.map { TelemetryRequestBody(telemetry: $0.telemetry) })
        var request = URLRequest(url: baseURL.appendingPathComponent("telemetry/events/batch"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try encoder.encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw HTTPDeliveryError.invalidResponse
        }
        guard [200, 202, 207].contains(httpResponse.statusCode) else {
            throw HTTPDeliveryError.unsuccessfulStatus(httpResponse.statusCode)
        }

        if data.isEmpty {
            return TelemetryBatchDeliveryResult(deliveredIDs: batch.map(\.id))
        }

        let decoded = try decoder.decode(TelemetryBatchResponseBody.self, from: data)
        return TelemetryBatchDeliveryResult(
            deliveredIDs: decoded.deliveredIDs,
            failedIDsByReason: decoded.failedIDsByReason
        )
    }
}

private nonisolated struct TelemetryBatchRequestBody: Encodable {
    let events: [TelemetryRequestBody]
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
            "severity": telemetry.severity.rawValue,
            "catalog_version": ObservabilityCatalog.catalogVersion
        ]) { _, new in new }
        requestID = telemetry.correlation.requestId
        traceID = telemetry.correlation.traceId
        actorID = telemetry.correlation.userId.flatMap(UUID.init(uuidString:))
    }
}

private nonisolated struct TelemetryBatchResponseBody: Decodable {
    let deliveredIDs: [UUID]
    let failedIDsByReason: [UUID: String]
}

private enum HTTPDeliveryError: Error {
    case invalidResponse
    case unsuccessfulStatus(Int)
}
