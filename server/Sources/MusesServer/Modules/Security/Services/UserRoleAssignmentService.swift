import Fluent
import Vapor

enum UserRoleAssignmentService {
    static func assignInitialRole(for user: User, on db: any Database) async throws {
        guard let userID = user.id else {
            throw Abort(.internalServerError, reason: "Cannot assign role to user without ID")
        }

        let desiredRoleName: String
        if user.accountType?.lowercased() == "creator" {
            desiredRoleName = "creator"
        } else {
            desiredRoleName = "member"
        }

        guard let role = try await Role.query(on: db)
            .filter(\.$name == desiredRoleName)
            .first(),
            let roleID = role.id
        else {
            throw Abort(.internalServerError, reason: "Role \(desiredRoleName) is not seeded")
        }

        let existing = try await UserRole.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$role.$id == roleID)
            .first()

        if existing == nil {
            try await UserRole(userID: userID, roleID: roleID).save(on: db)
        }
    }
}
