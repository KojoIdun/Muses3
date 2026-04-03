import Fluent
import Vapor

struct DeploymentController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let deployments = routes.grouped("deployments")
        deployments.get(use: list)
        deployments.get("recent", use: recent)
        deployments.post(use: create)
    }

    func list(req: Request) async throws -> DeploymentListResponseDTO {
        let query = try req.query.decode(DeploymentListQueryDTO.self)
        let pagination = OperationsQueryService.normalizePagination(page: query.page, perPage: query.perPage)
        return try await OperationsQueryService.paginateDeployments(
            req: req,
            environment: query.environment,
            versionPrefix: query.versionPrefix,
            pagination: pagination
        )
    }

    func recent(req: Request) async throws -> DeploymentListResponseDTO {
        let query = try req.query.decode(DeploymentListQueryDTO.self)
        let perPage = min(25, max(1, query.perPage ?? 5))
        let pagination = OperationsQueryService.Pagination(page: 1, perPage: perPage)

        return try await OperationsQueryService.paginateDeployments(
            req: req,
            environment: query.environment,
            versionPrefix: query.versionPrefix,
            pagination: pagination
        )
    }

    func create(req: Request) async throws -> DeploymentRecord {
        let payload = try req.content.decode(CreateDeploymentRecordDTO.self)
        let actor = req.authenticatedActor
        let record = DeploymentRecord(
            version: payload.version,
            environment: payload.environment.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            actorUserID: actor.isAuthenticated ? actor.id : nil,
            notes: payload.notes,
            deployedAt: Date()
        )
        try await record.save(on: req.db)
        return record
    }
}
