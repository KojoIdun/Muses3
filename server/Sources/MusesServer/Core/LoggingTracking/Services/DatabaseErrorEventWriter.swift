import Fluent

struct DatabaseErrorEventWriter: ErrorEventWriter {
    let database: any Database

    func write(_ event: ErrorEventPayload) async throws {
        let metadataJSON = try ObservabilityJSONCoder.encode(event.metadata)
        let record = ErrorEventRecord(payload: event, metadataJSON: metadataJSON)
        try await record.create(on: database)
    }
}
