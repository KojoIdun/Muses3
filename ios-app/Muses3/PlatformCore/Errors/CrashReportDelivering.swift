import Foundation

public protocol CrashReportDelivering: Sendable {
    func deliver(_ reports: [CrashStagingReportRecord]) async throws -> [UUID: String]
}

public nonisolated struct HTTPCrashReportDeliverer: CrashReportDelivering {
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

    public func deliver(_ reports: [CrashStagingReportRecord]) async throws -> [UUID: String] {
        var failuresByReportID: [UUID: String] = [:]

        for report in reports {
            do {
                try await deliverSingle(report)
            } catch {
                failuresByReportID[report.reportID] = String(describing: error)
            }
        }

        return failuresByReportID
    }

    private func deliverSingle(_ report: CrashStagingReportRecord) async throws {
        let payload = CrashTelemetryRequest(report: report)
        var request = URLRequest(url: baseURL.appendingPathComponent("telemetry/errors"))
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
            throw CrashReportDeliveryError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw CrashReportDeliveryError.unsuccessfulStatus(httpResponse.statusCode)
        }
    }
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
