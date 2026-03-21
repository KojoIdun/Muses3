import Fluent

struct CreateErrorEvent: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(ErrorEventRecord.schema)
            .id()
            .field("source_runtime", .string, .required)
            .field("error_family", .string, .required)
            .field("error_code", .string, .required)
            .field("error_category", .string, .required)
            .field("fingerprint", .string, .required)
            .field("severity", .string, .required)
            .field("occurred_at", .datetime, .required)
            .field("received_at", .datetime, .required)
            .field("user_id", .uuid)
            .field("session_id", .string)
            .field("device_id", .string)
            .field("request_id", .string)
            .field("trace_id", .string)
            .field("span_id", .string)
            .field("route_or_screen", .string)
            .field("feature_area", .string)
            .field("retryable", .bool, .required)
            .field("user_visible", .bool, .required)
            .field("app_version", .string)
            .field("build_number", .string)
            .field("os_version", .string)
            .field("server_release", .string)
            .field("message_sanitized", .string, .required)
            .field("debug_message_sanitized", .string)
            .field("metadata_json", .string, .required)
            .ignoreExisting()
            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(ErrorEventRecord.schema).ignoreMissing()
            .delete()
    }
}
