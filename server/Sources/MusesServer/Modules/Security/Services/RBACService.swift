import Fluent
import Vapor

enum RBACService {
    static func hasPermission(userID: UUID, permissionKey: String, on db: any Database) async throws -> Bool {
        let permissions = try await UserRole.query(on: db)
            .filter(\.$user.$id == userID)
            .join(RolePermission.self, on: \UserRole.$role.$id == \RolePermission.$role.$id)
            .join(Permission.self, on: \RolePermission.$permission.$id == \Permission.$id)
            .filter(Permission.self, \.$key == permissionKey)
            .all()

        return permissions.isEmpty == false
    }
}
