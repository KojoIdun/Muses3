import Fluent

struct CreateTelemetryEventStream: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryEventRecord.schema)
            .id()
            .field("event_name", .string, .required)
            .field("event_family", .string, .required)
            .field("source_runtime", .string, .required)
            .field("source_component", .string)
            .field("schema_version", .int, .required)
            .field("occurred_at_client", .datetime, .required)
            .field("received_at_server", .datetime, .required)
            .field("processed_at", .datetime)
            .field("user_id", .uuid)
            .field("anonymous_id", .string)
            .field("session_id", .string)
            .field("device_id", .string)
            .field("request_id", .string)
            .field("trace_id", .string)
            .field("span_id", .string)
            .field("feature_area", .string)
            .field("screen_or_route", .string)
            .field("privacy_class", .string)
            .field("sampling_rate", .double, .required)
            .field("dedupe_key", .string)
            .field("payload_json", .string, .required)
            .field("redacted_payload_json", .string)
            .field("ingestion_status", .string, .required)
            .field("drop_reason", .string)
            .ignoreExisting()
            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryEventRecord.schema).ignoreMissing()
            .delete()
    }
}
