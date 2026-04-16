import Foundation
import Fluent
import Vapor

protocol PostRepository: Sendable {
    func findByID(_ id: UUID, on db: any Database) async throws -> (any PostRepositoryRecord)?
    func findByAuthor(_ authorID: UUID, limit: Int, offset: Int, on db: any Database) async throws -> [any PostRepositoryRecord]
    func count(on db: any Database) async throws -> Int
}

protocol PostRepositoryRecord: Sendable {
    var id: UUID? { get }
    var authorID: UUID { get }
    var createdAt: Date? { get }
}
