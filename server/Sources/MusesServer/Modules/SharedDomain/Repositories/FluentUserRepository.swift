import Fluent
import Foundation

struct FluentUserRepository: UserRepository {
    func findByID(_ id: UUID, on db: any Database) async throws -> (any UserRepositoryRecord)? {
        guard let model = try await User.find(id, on: db) else { return nil }
        return UserRecord(model: model)
    }

    func findAll(limit: Int, offset: Int, on db: any Database) async throws -> [any UserRepositoryRecord] {
        try await User.query(on: db)
            .sort(\.$createdAt, .descending)
            .limit(min(limit, 100))
            .offset(max(offset, 0))
            .all()
            .map { UserRecord(model: $0) }
    }

    func count(on db: any Database) async throws -> Int {
        try await User.query(on: db).count()
    }
}

private struct UserRecord: UserRepositoryRecord {
    let id: UUID?
    let username: String
    let displayName: String?
    let createdAt: Date?

    init(model: User) {
        self.id = model.id
        self.username = model.username
        self.displayName = model.displayName
        self.createdAt = model.createdAt
    }
}
