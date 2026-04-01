import Foundation
import Vapor

private enum AttemptWriterUnavailableLoggedStorageKey: StorageKey {
    typealias Value = Bool
}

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
        guard let writer = app.telemetryIngestionAttemptWriter else {
            if app.storage[AttemptWriterUnavailableLoggedStorageKey.self] != true {
                app.logger.debug(
                    "Telemetry attempt writer unavailable; skipping attempt record",
                    metadata: [
                        "source_runtime": .string(sourceRuntime),
                        "validation_result": .string(validationResult)
                    ]
                )
                app.storage[AttemptWriterUnavailableLoggedStorageKey.self] = true
            }
            return
        }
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
                "server_catalog_version": .string(serverCatalogVersion),
                "retryable": .stringConvertible(retryable),
                "payload_size_bytes": .stringConvertible(payloadSizeBytes),
                "error": .string(String(describing: error))
            ]
            if let clientCatalogVersion {
                metadata["client_catalog_version"] = .string(clientCatalogVersion)
            }
            if let eventID {
                metadata["event_id"] = .string(eventID.uuidString)
            }
            if let httpStatus {
                metadata["http_status"] = .stringConvertible(httpStatus)
            }
            if let errorCode {
                metadata["error_code"] = .string(errorCode)
            }
            app.logger.warning(
                "Telemetry attempt recording failed",
                metadata: metadata
            )
        }
    }
}
