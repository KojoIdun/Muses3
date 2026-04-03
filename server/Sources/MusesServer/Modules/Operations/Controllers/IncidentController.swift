import Fluent
import Vapor

struct IncidentController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let incidents = routes.grouped("incidents")
        incidents.get(use: list)
        incidents.post(use: create)
        incidents.patch(":incidentID", "status", use: updateStatus)
    }

    func list(req: Request) async throws -> [Incident] {
        try await Incident.query(on: req.db).sort(\.$createdAt, .descending).all()
    }

    func create(req: Request) async throws -> Incident {
        let payload = try req.content.decode(CreateIncidentDTO.self)
        let actor = req.authenticatedActor
        let incident = Incident(
            title: payload.title,
            severity: payload.severity,
            status: "open",
            ownerUserID: actor.isAuthenticated ? actor.id : nil,
            details: payload.details
        )
        try await incident.save(on: req.db)
        return incident
    }

    func updateStatus(req: Request) async throws -> Incident {
        guard let incident = try await Incident.find(req.parameters.get("incidentID"), on: req.db) else {
            throw Abort(.notFound, reason: "Incident not found")
        }

        let payload = try req.content.decode(UpdateIncidentStatusDTO.self)
        incident.status = payload.status
        try await incident.save(on: req.db)
        return incident
    }
}
