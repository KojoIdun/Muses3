import Foundation
import Fluent
import Vapor

protocol GroupRepository: Sendable {
    func findByID(_ id: UUID, on db: any Database) async throws -> (any GroupRepositoryRecord)?
    func findAll(limit: Int, offset: Int, on db: any Database) async throws -> [any GroupRepositoryRecord]
    func count(on db: any Database) async throws -> Int
}

protocol GroupRepositoryRecord: Sendable {
    var id: UUID? { get }
    var name: String { get }
    var createdAt: Date? { get }
}
