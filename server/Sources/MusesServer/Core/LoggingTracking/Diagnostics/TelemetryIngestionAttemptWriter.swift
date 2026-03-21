import Foundation

struct TelemetryIngestionAttempt: Sendable {
    let eventID: UUID?
    let sourceRuntime: String
    let clientCatalogVersion: String?
    let serverCatalogVersion: String
    let catalogVersionStatus: TelemetryCatalogVersionStatus
    let receivedAt: Date
    let httpStatus: Int?
    let validationResult: String
    let errorCode: String?
    let retryable: Bool
    let payloadSizeBytes: Int
}

protocol TelemetryIngestionAttemptWriter: Sendable {
    func write(_ attempt: TelemetryIngestionAttempt) async throws
}

struct NoOpTelemetryIngestionAttemptWriter: TelemetryIngestionAttemptWriter {
    func write(_ attempt: TelemetryIngestionAttempt) async throws {}
}
