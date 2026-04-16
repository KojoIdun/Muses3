import Foundation
import Fluent

/// Fluent model for the `profile_metrics` table.
/// Stores computed metrics (follower/following/friend counts and scores) for each user.
/// These are owner/admin guarded and never exposed to public viewers.
final class ProfileMetrics: Model {

    static let schema = "profile_metrics"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "user_id")
    var userID: UUID

    @Field(key: "follower_count")
    var followerCount: Int

    @Field(key: "following_count")
    var followingCount: Int

    @Field(key: "friend_count")
    var friendCount: Int

    @Field(key: "post_count")
    var postCount: Int

    @Field(key: "like_count")
    var likeCount: Int

    @Field(key: "shop_item_count")
    var shopItemCount: Int

    @Field(key: "moodboard_count")
    var moodboardCount: Int

    @Field(key: "trust_score")
    var trustScore: Double

    @Field(key: "completion_score")
    var completionScore: Double

    @OptionalField(key: "last_computed_at")
    var lastComputedAt: Date?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        userID: UUID,
        followerCount: Int = 0,
        followingCount: Int = 0,
        friendCount: Int = 0,
        postCount: Int = 0,
        likeCount: Int = 0,
        shopItemCount: Int = 0,
        moodboardCount: Int = 0,
        trustScore: Double = 0.0,
        completionScore: Double = 0.0
    ) {
        self.id = id
        self.userID = userID
        self.followerCount = followerCount
        self.followingCount = followingCount
        self.friendCount = friendCount
        self.postCount = postCount
        self.likeCount = likeCount
        self.shopItemCount = shopItemCount
        self.moodboardCount = moodboardCount
        self.trustScore = trustScore
        self.completionScore = completionScore
    }
}

extension ProfileMetrics: @unchecked Sendable {}
