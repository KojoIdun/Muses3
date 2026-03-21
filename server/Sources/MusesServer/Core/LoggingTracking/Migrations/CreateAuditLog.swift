import Fluent

struct CreateAuditLog: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(AuditLogRecord.schema)
            .id()
            .field("occurred_at", .datetime, .required)
            .field("actor_type", .string, .required)
            .field("actor_user_id", .uuid)
            .field("actor_admin_id", .uuid)
            .field("target_type", .string)
            .field("target_id", .string)
            .field("action_name", .string, .required)
            .field("request_id", .string)
            .field("trace_id", .string)
            .field("ip_hash", .string)
            .field("user_agent_hash", .string)
            .field("result", .string, .required)
            .field("reason_code", .string)
            .field("before_json", .string)
            .field("after_json", .string)
            .field("metadata_json", .string, .required)
            .ignoreExisting()
            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(AuditLogRecord.schema).ignoreMissing()
            .delete()
    }
}
