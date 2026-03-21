import Fluent

struct CreateTelemetryIngestionAttempt: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema)
            .id()
            .field("event_id", .uuid)
            .field("source_runtime", .string, .required)
            .field("received_at", .datetime, .required)
            .field("http_status", .int)
            .field("validation_result", .string, .required)
            .field("error_code", .string)
            .field("retryable", .bool, .required)
            .field("payload_size_bytes", .int, .required)
            .ignoreExisting()
            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema).ignoreMissing()
            .delete()
    }
}
