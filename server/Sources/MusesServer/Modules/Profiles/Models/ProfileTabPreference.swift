import Foundation
import Fluent

/// Fluent model for the `profile_tab_preferences` table.
/// Stores per-user tab ordering and visibility preferences.
final class ProfileTabPreference: Model {

    static let schema = "profile_tab_preferences"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "user_id")
    var userID: UUID

    @Field(key: "tab_key")
    var tabKey: String  // 'showcase' | 'collections' | 'creatorShop' | 'moodboard' | 'posts' | 'reposts' | 'likes'

    @OptionalField(key: "position")
    var position: Int?  // Display order (0-indexed)

    @Field(key: "is_enabled")
    var isEnabled: Bool

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        userID: UUID,
        tabKey: String,
        position: Int? = nil,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.userID = userID
        self.tabKey = tabKey
        self.position = position
        self.isEnabled = isEnabled
    }
}

extension ProfileTabPreference: @unchecked Sendable {}
