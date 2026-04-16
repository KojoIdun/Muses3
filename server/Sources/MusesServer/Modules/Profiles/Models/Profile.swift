import Fluent
import Vapor

/// Fluent model for the `profiles` table.
/// Stores profile-specific settings (visibility, searchability) linked to a user.
final class Profile: Model {

    static let schema = "profiles"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "user_id")
    var userID: UUID

    @Field(key: "visibility_mode")
    var visibilityMode: String  // 'public' | 'private'

    @Field(key: "is_searchable")
    var isSearchable: Bool

    @Field(key: "projection_version")
    var projectionVersion: Int

    @OptionalField(key: "projection_cache_invalidated_at")
    var projectionCacheInvalidatedAt: Date?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        userID: UUID,
        visibilityMode: String = "public",
        isSearchable: Bool = true,
        projectionVersion: Int = 0
    ) {
        self.id = id
        self.userID = userID
        self.visibilityMode = visibilityMode
        self.isSearchable = isSearchable
        self.projectionVersion = projectionVersion
    }
}

extension Profile: @unchecked Sendable {}
