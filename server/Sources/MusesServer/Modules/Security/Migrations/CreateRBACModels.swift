import Fluent

struct CreateRBACModels: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema("roles")
            .id()
            .field("name", .string, .required)
            .field("description", .string)
            .unique(on: "name")
            .create()

        try await database.schema("permissions")
            .id()
            .field("key", .string, .required)
            .field("description", .string)
            .unique(on: "key")
            .create()

        try await database.schema("user_roles")
            .id()
            .field("user_id", .uuid, .required, .references(User.schema, .id, onDelete: .cascade))
            .field("role_id", .uuid, .required, .references(Role.schema, .id, onDelete: .cascade))
            .field("created_at", .datetime)
            .unique(on: "user_id", "role_id")
            .create()

        try await database.schema("role_permissions")
            .id()
            .field("role_id", .uuid, .required, .references(Role.schema, .id, onDelete: .cascade))
            .field("permission_id", .uuid, .required, .references(Permission.schema, .id, onDelete: .cascade))
            .field("created_at", .datetime)
            .unique(on: "role_id", "permission_id")
            .create()

        let adminRole = Role(name: "admin", description: "Platform administrators")
        let creatorRole = Role(name: "creator", description: "Creator users")
        let memberRole = Role(name: "member", description: "Default authenticated users")
        try await adminRole.save(on: database)
        try await creatorRole.save(on: database)
        try await memberRole.save(on: database)

        let adminPermission = Permission(key: "system.admin", description: "Administrative access")
        let incidentPermission = Permission(key: "incident.manage", description: "Create/update incidents")
        let deploymentPermission = Permission(key: "deployment.manage", description: "Track deployments")
        let compliancePermission = Permission(key: "compliance.view", description: "View compliance status")
        try await adminPermission.save(on: database)
        try await incidentPermission.save(on: database)
        try await deploymentPermission.save(on: database)
        try await compliancePermission.save(on: database)

        guard let adminRoleID = adminRole.id else { return }
        for permission in [adminPermission, incidentPermission, deploymentPermission, compliancePermission] {
            if let permissionID = permission.id {
                try await RolePermission(roleID: adminRoleID, permissionID: permissionID).save(on: database)
            }
        }
    }

    func revert(on database: any Database) async throws {
        try await database.schema("role_permissions").delete()
        try await database.schema("user_roles").delete()
        try await database.schema("permissions").delete()
        try await database.schema("roles").delete()
    }
}
