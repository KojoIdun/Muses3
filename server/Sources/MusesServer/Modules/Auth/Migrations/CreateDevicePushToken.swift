import Fluent

/// Migration creating the `device_push_tokens` table.
/// One row per registered device token. Tokens are upserted on registration
/// so the table holds only the current valid token per physical device.
struct CreateDevicePushToken: Migration {

    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema("device_push_tokens")
            .id()
            .field("user_id", .uuid, .required,
                   .references("users", "id", onDelete: .cascade))
            .field("token", .string, .required)
            .field("platform", .string, .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "token")
            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema("device_push_tokens").delete()
    }
}
