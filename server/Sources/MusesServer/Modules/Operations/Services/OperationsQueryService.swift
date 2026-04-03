import Fluent
import Vapor

enum OperationsQueryService {
    struct Pagination {
        let page: Int
        let perPage: Int
        var offset: Int { (page - 1) * perPage }
    }

    static let allowedIncidentSeverities: Set<String> = ["low", "medium", "high", "critical"]
    static let allowedIncidentStatuses: Set<String> = ["open", "acknowledged", "resolved"]

    static func normalizePagination(page: Int?, perPage: Int?) -> Pagination {
        let resolvedPage = max(1, page ?? 1)
        let resolvedPerPage = min(100, max(1, perPage ?? 25))
        return Pagination(page: resolvedPage, perPage: resolvedPerPage)
    }

    static func normalizeOptionalToken(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed.isEmpty ? nil : trimmed
    }

    static func requireIncidentStatus(_ raw: String?) throws -> String? {
        guard let token = normalizeOptionalToken(raw) else { return nil }
        guard allowedIncidentStatuses.contains(token) else {
            throw Abort(.badRequest, reason: "Invalid status filter. Expected open, acknowledged, or resolved.")
        }
        return token
    }

    static func requireIncidentSeverity(_ raw: String?) throws -> String? {
        guard let token = normalizeOptionalToken(raw) else { return nil }
        guard allowedIncidentSeverities.contains(token) else {
            throw Abort(.badRequest, reason: "Invalid severity filter. Expected low, medium, high, or critical.")
        }
        return token
    }

    static func applyIncidentFilters(
        query: QueryBuilder<Incident>,
        status: String?,
        severity: String?
    ) -> QueryBuilder<Incident> {
        let filteredByStatus: QueryBuilder<Incident>
        if let status {
            filteredByStatus = query.filter(\.$status == status)
        } else {
            filteredByStatus = query
        }

        if let severity {
            return filteredByStatus.filter(\.$severity == severity)
        }

        return filteredByStatus
    }

    static func applyDeploymentFilters(
        query: QueryBuilder<DeploymentRecord>,
        environment: String?
    ) -> QueryBuilder<DeploymentRecord> {
        let normalizedEnvironment = normalizeOptionalToken(environment)
        if let normalizedEnvironment {
            return query.filter(\.$environment == normalizedEnvironment)
        }
        return query
    }

    static func paginateIncidents(
        req: Request,
        status: String?,
        severity: String?,
        pagination: Pagination
    ) async throws -> IncidentListResponseDTO {
        var base = Incident.query(on: req.db)
            .sort(\.$createdAt, .descending)
            .range(pagination.offset..<(pagination.offset + pagination.perPage))

        base = applyIncidentFilters(query: base, status: status, severity: severity)

        let incidents = try await base.all()

        return IncidentListResponseDTO(
            items: incidents,
            meta: PaginationMetaDTO(
                page: pagination.page,
                perPage: pagination.perPage,
                returnedCount: incidents.count
            )
        )
    }

    static func paginateDeployments(
        req: Request,
        environment: String?,
        versionPrefix: String?,
        pagination: Pagination
    ) async throws -> DeploymentListResponseDTO {
        var base = DeploymentRecord.query(on: req.db)
            .sort(\.$deployedAt, .descending)
            .range(pagination.offset..<(pagination.offset + pagination.perPage))

        base = applyDeploymentFilters(query: base, environment: environment)

        let fetched = try await base.all()
        let normalizedPrefix = normalizeOptionalToken(versionPrefix)
        let deployments: [DeploymentRecord]
        if let normalizedPrefix {
            deployments = fetched.filter { $0.version.lowercased().hasPrefix(normalizedPrefix) }
        } else {
            deployments = fetched
        }

        return DeploymentListResponseDTO(
            items: deployments,
            meta: PaginationMetaDTO(
                page: pagination.page,
                perPage: pagination.perPage,
                returnedCount: deployments.count
            )
        )
    }
}
