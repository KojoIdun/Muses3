import Foundation
import Vapor

private enum AttemptWriterUnavailableLoggedStorageKey: StorageKey {
    typealias Value = Bool
}

struct TelemetryAttemptRecordingStage {
    struct RecordRequest: Sendable {
        let eventID: UUID?
        let sourceRuntime: String
        let clientCatalogVersion: String?
        let serverCatalogVersion: String
        let catalogVersionStatus: TelemetryCatalogVersionStatus
        let httpStatus: Int?
        let validationResult: String
        let errorCode: String?
        let retryable: Bool
        let payloadSizeBytes: Int

        var attempt: TelemetryIngestionAttempt {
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
        }

        var unavailableWriterMetadata: Logger.Metadata {
            [
                "source_runtime": .string(sourceRuntime),
                "validation_result": .string(validationResult)
            ]
        }

        var failureLogMetadata: Logger.Metadata {
            var metadata: Logger.Metadata = [
                "source_runtime": .string(sourceRuntime),
                "validation_result": .string(validationResult),
                "catalog_version_status": .string(catalogVersionStatus.rawValue),
                "server_catalog_version": .string(serverCatalogVersion),
                "retryable": .stringConvertible(retryable),
                "payload_size_bytes": .stringConvertible(payloadSizeBytes),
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
            return metadata
        }
    }

    func record(on app: Application, request: RecordRequest) async {
        guard let writer = app.telemetryIngestionAttemptWriter else {
            if app.storage[AttemptWriterUnavailableLoggedStorageKey.self] != true {
                app.logger.debug(
                    "Telemetry attempt writer unavailable; skipping attempt record",
                    metadata: request.unavailableWriterMetadata
                )
                app.storage[AttemptWriterUnavailableLoggedStorageKey.self] = true
            }
            return
        }
        do {
            try await writer.write(request.attempt)
        } catch {
            var metadata = request.failureLogMetadata
            metadata["error"] = .string(String(describing: error))
            app.logger.warning(
                "Telemetry attempt recording failed",
                metadata: metadata
            )
        }
    }
}
