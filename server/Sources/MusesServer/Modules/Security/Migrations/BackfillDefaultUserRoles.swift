import Fluent

struct BackfillDefaultUserRoles: AsyncMigration {
    func prepare(on database: any Database) async throws {
        guard let memberRole = try await Role.query(on: database)
            .filter(\.$name == "member")
            .first(),
            let memberRoleID = memberRole.id
        else {
            return
        }

        let users = try await User.query(on: database).all()
        for user in users {
            guard let userID = user.id else { continue }
            let hasRole = try await UserRole.query(on: database)
                .filter(\.$user.$id == userID)
                .first() != nil

            if hasRole == false {
                try await UserRole(userID: userID, roleID: memberRoleID).save(on: database)
            }
        }
    }

    func revert(on database: any Database) async throws {
        // Intentionally no-op to avoid removing legitimate user role assignments after backfill.
        _ = database
    }
}
