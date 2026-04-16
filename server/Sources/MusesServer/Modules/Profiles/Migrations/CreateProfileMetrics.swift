import Fluent

/// Migration responsible for creating the `profile_metrics` table.
/// Stores relationship counts and user scores derived from the relationship graph
/// and user engagement signals. These are owner/admin guarded and never exposed to public viewers.
struct CreateProfileMetrics: AsyncMigration {

    func prepare(on database: any Database) async throws {
        try await database.schema("profile_metrics")
            .id()
            .field("user_id", .uuid, .required, .references("users", "id"))
            .field("follower_count", .int, .required, .sql(.default(0)))
            .field("following_count", .int, .required, .sql(.default(0)))
            .field("friend_count", .int, .required, .sql(.default(0)))
            .field("post_count", .int, .required, .sql(.default(0)))
            .field("like_count", .int, .required, .sql(.default(0)))
            .field("shop_item_count", .int, .required, .sql(.default(0)))
            .field("moodboard_count", .int, .required, .sql(.default(0)))
            .field("trust_score", .double, .required, .sql(.default(0.0)))
            .field("completion_score", .double, .required, .sql(.default(0.0)))
            .field("last_computed_at", .datetime)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "user_id")  // One metrics record per user
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema("profile_metrics").delete()
    }
}
