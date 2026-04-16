import Foundation
import Fluent
import Vapor

protocol UserRepository: Sendable {
    func findByID(_ id: UUID, on db: any Database) async throws -> (any UserRepositoryRecord)?
    func findAll(limit: Int, offset: Int, on db: any Database) async throws -> [any UserRepositoryRecord]
    func count(on db: any Database) async throws -> Int
}

protocol UserRepositoryRecord: Sendable {
    var id: UUID? { get }
    var username: String { get }
    var displayName: String? { get }
    var createdAt: Date? { get }
}
