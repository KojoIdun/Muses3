import Fluent
import Foundation

final class UserRole: Model {
    static let schema = "user_roles"

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "user_id")
    var user: User

    @Parent(key: "role_id")
    var role: Role

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    init() {}

    init(id: UUID? = nil, userID: UUID, roleID: UUID) {
        self.id = id
        self.$user.id = userID
        self.$role.id = roleID
    }
}

extension UserRole: @unchecked Sendable {}
