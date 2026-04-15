import Fluent
import Vapor

/// Persisted device push token associated with an authenticated user.
/// Tokens are stored per-device and replaced on re-registration so only
/// the most recent token per device is active.
final class DevicePushToken: Model, Content, @unchecked Sendable {

    static let schema = "device_push_tokens"

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "user_id")
    var user: User

    /// Hex-encoded APNs or FCM device token.
    @Field(key: "token")
    var token: String

    /// Delivery platform — "apns" for Apple Push Notification service.
    @Field(key: "platform")
    var platform: String

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        userID: UUID,
        token: String,
        platform: String
    ) {
        self.id = id
        self.$user.id = userID
        self.token = token
        self.platform = platform
    }
}
