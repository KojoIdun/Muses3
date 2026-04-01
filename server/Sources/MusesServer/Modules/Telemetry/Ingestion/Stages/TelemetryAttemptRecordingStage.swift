import Foundation
import Vapor

struct TelemetryAttemptRecordingStage {
    func record(
        on app: Application,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        serverCatalogVersion: String,
        catalogVersionStatus: TelemetryCatalogVersionStatus,
        httpStatus: Int?,
        validationResult: String,
        errorCode: String?,
        retryable: Bool,
        payloadSizeBytes: Int
    ) async {
        guard let writer = app.telemetryIngestionAttemptWriter else { return }
        do {
            try await writer.write(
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
        } catch {
            var metadata: Logger.Metadata = [
                "source_runtime": .string(sourceRuntime),
                "validation_result": .string(validationResult),
                "catalog_version_status": .string(catalogVersionStatus.rawValue),
                "error": .string(String(describing: error))
            ]
            if let eventID {
                metadata["event_id"] = .string(eventID.uuidString)
            }
            if let httpStatus {
                metadata["http_status"] = .stringConvertible(httpStatus)
            }
            app.logger.warning(
                "Telemetry attempt recording failed",
                metadata: metadata
            )
        }
    }
}
