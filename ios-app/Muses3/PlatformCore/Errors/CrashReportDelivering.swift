import Foundation

public protocol CrashReportDelivering: Sendable {
    func deliver(_ reports: [CrashStagingReportRecord]) async throws -> [UUID: String]
}

public final class HTTPCrashReportDeliverer: CrashReportDelivering {
    private let session: URLSession
    private let baseURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public nonisolated init(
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

    public func deliver(_ reports: [CrashStagingReportRecord]) async throws -> [UUID: String] {
        guard reports.isEmpty == false else { return [:] }

        let payload = CrashTelemetryBatchRequest(events: reports.map(CrashTelemetryRequest.init(report:)))
        var request = URLRequest(url: baseURL.appendingPathComponent("telemetry/errors/batch"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try encoder.encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw CrashReportDeliveryError.invalidResponse
        }
        guard [200, 202, 207].contains(httpResponse.statusCode) else {
            throw CrashReportDeliveryError.unsuccessfulStatus(httpResponse.statusCode)
        }

        if data.isEmpty {
            return [:]
        }

        let decoded = try decoder.decode(CrashTelemetryBatchResponse.self, from: data)
        return decoded.failedIDsByReason
    }
}

private nonisolated struct CrashTelemetryBatchRequest: Encodable {
    let events: [CrashTelemetryRequest]
}

private nonisolated struct CrashTelemetryBatchResponse: Decodable {
    let deliveredIDs: [UUID]
    let failedIDsByReason: [UUID: String]
}

private nonisolated struct CrashTelemetryRequest: Encodable {
    let id: UUID
    let name: String
    let occurredAt: Date
    let payload: [String: String]
    let requestID: String?
    let traceID: String?
    let actorID: UUID?

    init(report: CrashStagingReportRecord) {
        id = report.reportID
        name = ObservabilityCatalog.Errors.reportCaptured
        occurredAt = report.stagedAt
        payload = report.error.metadata.merging([
            "error_code": report.error.code.rawValue,
            "error_category": report.error.category.rawValue,
            "severity": report.error.severity.rawValue,
            "catalog_version": ObservabilityCatalog.catalogVersion,
            "retry_policy": report.error.retryPolicy.rawValue,
            "user_visibility": report.error.userVisibility.rawValue,
            "retryable": String(report.error.retryable),
            "message": report.error.message,
            "runtime": "ios",
            "source": "crash_reporter",
            "breadcrumb_count": String(report.breadcrumbs.count),
            "attachment_count": String(report.attachmentPayloads.count)
        ]) { _, new in new }
        requestID = report.error.correlation.requestId
        traceID = report.error.correlation.traceId
        actorID = report.error.correlation.userId.flatMap(UUID.init(uuidString:))
    }
}

private enum CrashReportDeliveryError: Error {
    case invalidResponse
    case unsuccessfulStatus(Int)
}
