import Fluent

struct CreateRequestTrace: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(RequestTraceRecord.schema)
            .id()
            .field("request_id", .string, .required)
            .field("trace_id", .string, .required)
            .field("route_name", .string, .required)
            .field("method", .string, .required)
            .field("user_id", .uuid)
            .field("status_code", .int, .required)
            .field("started_at", .datetime, .required)
            .field("ended_at", .datetime, .required)
            .field("duration_ms", .int, .required)
            .field("db_duration_ms", .int)
            .field("cache_duration_ms", .int)
            .field("external_io_duration_ms", .int)
            .field("rate_limited", .bool, .required, .sql(.default(false)))
            .field("error_fingerprint", .string)
            .unique(on: "request_id")
            .ignoreExisting()
            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(RequestTraceRecord.schema).ignoreMissing()
            .delete()
    }
}
