import Fluent
import Vapor

struct IncidentController: RouteCollection {
    private let allowedSeverities: Set<String> = ["low", "medium", "high", "critical"]
    private let allowedStatuses: Set<String> = ["open", "acknowledged", "resolved"]

    func boot(routes: any RoutesBuilder) throws {
        let incidents = routes.grouped("incidents")
        incidents.get(use: list)
        incidents.get("open", use: listOpen)
        incidents.post(use: create)
        incidents.patch(":incidentID", "status", use: updateStatus)
        incidents.get(":incidentID", "verify-integrity", use: verifyIntegrity)
    }

    func list(req: Request) async throws -> IncidentListResponseDTO {
        let query = try req.query.decode(IncidentListQueryDTO.self)
        let pagination = OperationsQueryService.normalizePagination(page: query.page, perPage: query.perPage)
        let status = try OperationsQueryService.requireIncidentStatus(query.status)
        let severity = try OperationsQueryService.requireIncidentSeverity(query.severity)
        return try await OperationsQueryService.paginateIncidents(req: req, status: status, severity: severity, pagination: pagination)
    }

    func listOpen(req: Request) async throws -> IncidentListResponseDTO {
        let query = try req.query.decode(IncidentListQueryDTO.self)
        let pagination = OperationsQueryService.normalizePagination(page: query.page, perPage: query.perPage)
        let severity = try OperationsQueryService.requireIncidentSeverity(query.severity)
        return try await OperationsQueryService.paginateIncidents(req: req, status: "open", severity: severity, pagination: pagination)
    }

    func create(req: Request) async throws -> Incident {
        let payload = try req.content.decode(CreateIncidentDTO.self)
        let severity = payload.severity.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard allowedSeverities.contains(severity) else {
            throw Abort(.badRequest, reason: "Invalid severity. Expected one of: low, medium, high, critical")
        }

        let actor = req.authenticatedActor
        let incident = Incident(
            title: payload.title,
            severity: severity,
            status: "open",
            ownerUserID: actor.isAuthenticated ? actor.id : nil,
            details: payload.details
        )
        incident.integrityHash = IntegrityHasher.incidentHash(
            title: incident.title,
            severity: incident.severity,
            status: incident.status,
            ownerUserID: incident.ownerUserID,
            details: incident.details,
            acknowledgedAt: incident.acknowledgedAt,
            resolvedAt: incident.resolvedAt
        )
        try await incident.save(on: req.db)
        return incident
    }

    func updateStatus(req: Request) async throws -> Incident {
        guard let incident = try await Incident.find(req.parameters.get("incidentID"), on: req.db) else {
            throw Abort(.notFound, reason: "Incident not found")
        }

        let payload = try req.content.decode(UpdateIncidentStatusDTO.self)
        let status = payload.status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard allowedStatuses.contains(status) else {
            throw Abort(.badRequest, reason: "Invalid status. Expected one of: open, acknowledged, resolved")
        }

        incident.status = status
        if status == "acknowledged" {
            incident.acknowledgedAt = Date()
            incident.resolvedAt = nil
        } else if status == "resolved" {
            if incident.acknowledgedAt == nil {
                incident.acknowledgedAt = Date()
            }
            incident.resolvedAt = Date()
        } else {
            incident.acknowledgedAt = nil
            incident.resolvedAt = nil
        }

        incident.integrityHash = IntegrityHasher.incidentHash(
            title: incident.title,
            severity: incident.severity,
            status: incident.status,
            ownerUserID: incident.ownerUserID,
            details: incident.details,
            acknowledgedAt: incident.acknowledgedAt,
            resolvedAt: incident.resolvedAt
        )

        try await incident.save(on: req.db)
        return incident
    }

    func verifyIntegrity(req: Request) async throws -> IntegrityVerificationResponseDTO {
        guard let incident = try await Incident.find(req.parameters.get("incidentID"), on: req.db),
              let incidentID = incident.id
        else {
            throw Abort(.notFound, reason: "Incident not found")
        }

        let expected = IntegrityHasher.incidentHash(
            title: incident.title,
            severity: incident.severity,
            status: incident.status,
            ownerUserID: incident.ownerUserID,
            details: incident.details,
            acknowledgedAt: incident.acknowledgedAt,
            resolvedAt: incident.resolvedAt
        )

        return IntegrityVerificationResponseDTO(
            entity: "incident",
            entityID: incidentID,
            valid: incident.integrityHash == expected,
            expectedHash: expected,
            storedHash: incident.integrityHash
        )
    }
}
