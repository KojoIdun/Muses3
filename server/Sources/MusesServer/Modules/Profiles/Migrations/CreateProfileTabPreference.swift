import Fluent

/// Migration responsible for creating the `profile_tab_preferences` table.
/// Stores user-customizable tab ordering and visibility preferences.
/// Each row represents one user's preference for one tab.
struct CreateProfileTabPreference: AsyncMigration {

    func prepare(on database: any Database) async throws {
        try await database.schema("profile_tab_preferences")
            .id()
            .field("user_id", .uuid, .required, .references("users", "id"))
            .field("tab_key", .string, .required)  // 'showcase' | 'collections' | 'creatorShop' | 'moodboard' | 'posts' | 'reposts' | 'likes'
            .field("position", .int)  // Display order (0-indexed)
            .field("is_enabled", .bool, .required, .sql(.default(true)))  // Whether this tab is visible
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "user_id", "tab_key")  // One preference per tab per user
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema("profile_tab_preferences").delete()
    }
}
