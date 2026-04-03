import Fluent
import Vapor

struct DeploymentController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let deployments = routes.grouped("deployments")
        deployments.get(use: list)
        deployments.get("recent", use: recent)
        deployments.post(use: create)
        deployments.get(":deploymentID", "verify-integrity", use: verifyIntegrity)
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
        record.integrityHash = IntegrityHasher.deploymentHash(
            version: record.version,
            environment: record.environment,
            actorUserID: record.actorUserID,
            notes: record.notes,
            deployedAt: record.deployedAt
        )
        try await record.save(on: req.db)
        return record
    }

    func verifyIntegrity(req: Request) async throws -> IntegrityVerificationResponseDTO {
        guard let deployment = try await DeploymentRecord.find(req.parameters.get("deploymentID"), on: req.db),
              let deploymentID = deployment.id
        else {
            throw Abort(.notFound, reason: "Deployment not found")
        }

        let expected = IntegrityHasher.deploymentHash(
            version: deployment.version,
            environment: deployment.environment,
            actorUserID: deployment.actorUserID,
            notes: deployment.notes,
            deployedAt: deployment.deployedAt
        )

        return IntegrityVerificationResponseDTO(
            entity: "deployment",
            entityID: deploymentID,
            valid: deployment.integrityHash == expected,
            expectedHash: expected,
            storedHash: deployment.integrityHash
        )
    }
}
