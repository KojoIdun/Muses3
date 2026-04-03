import Fluent
import Vapor

struct DeploymentController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let deployments = routes.grouped("deployments")
        deployments.get(use: list)
        deployments.post(use: create)
    }

    func list(req: Request) async throws -> [DeploymentRecord] {
        try await DeploymentRecord.query(on: req.db).sort(\.$deployedAt, .descending).all()
    }

    func create(req: Request) async throws -> DeploymentRecord {
        let payload = try req.content.decode(CreateDeploymentRecordDTO.self)
        let actor = req.authenticatedActor
        let record = DeploymentRecord(
            version: payload.version,
            environment: payload.environment,
            actorUserID: actor.isAuthenticated ? actor.id : nil,
            notes: payload.notes,
            deployedAt: Date()
        )
        try await record.save(on: req.db)
        return record
    }
}
