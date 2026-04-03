import Fluent
import Foundation

final class RolePermission: Model {
    static let schema = "role_permissions"

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "role_id")
    var role: Role

    @Parent(key: "permission_id")
    var permission: Permission

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    init() {}

    init(id: UUID? = nil, roleID: UUID, permissionID: UUID) {
        self.id = id
        self.$role.id = roleID
        self.$permission.id = permissionID
    }
}

extension RolePermission: @unchecked Sendable {}
