import Fluent

struct DatabaseTelemetryIngestionAttemptWriter: TelemetryIngestionAttemptWriter {
    let database: any Database

    func write(_ attempt: TelemetryIngestionAttempt) async throws {
        let record = TelemetryIngestionAttemptRecord(
            eventID: attempt.eventID,
            sourceRuntime: attempt.sourceRuntime,
            clientCatalogVersion: attempt.clientCatalogVersion,
            serverCatalogVersion: attempt.serverCatalogVersion,
            catalogVersionStatus: attempt.catalogVersionStatus.rawValue,
            receivedAt: attempt.receivedAt,
            httpStatus: attempt.httpStatus,
            validationResult: attempt.validationResult,
            errorCode: attempt.errorCode,
            retryable: attempt.retryable,
            payloadSizeBytes: attempt.payloadSizeBytes
        )
        try await record.create(on: database)
    }
}
