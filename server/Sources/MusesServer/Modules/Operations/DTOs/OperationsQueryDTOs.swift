import Vapor

struct IncidentListQueryDTO: Content {
    let status: String?
    let severity: String?
    let page: Int?
    let perPage: Int?

    init(status: String? = nil, severity: String? = nil, page: Int? = nil, perPage: Int? = nil) {
        self.status = status
        self.severity = severity
        self.page = page
        self.perPage = perPage
    }
}

struct DeploymentListQueryDTO: Content {
    let environment: String?
    let versionPrefix: String?
    let page: Int?
    let perPage: Int?

    init(environment: String? = nil, versionPrefix: String? = nil, page: Int? = nil, perPage: Int? = nil) {
        self.environment = environment
        self.versionPrefix = versionPrefix
        self.page = page
        self.perPage = perPage
    }
}

struct PaginationMetaDTO: Content {
    let page: Int
    let perPage: Int
    let returnedCount: Int
}

struct IncidentListResponseDTO: Content {
    let items: [Incident]
    let meta: PaginationMetaDTO
}

struct DeploymentListResponseDTO: Content {
    let items: [DeploymentRecord]
    let meta: PaginationMetaDTO
}
