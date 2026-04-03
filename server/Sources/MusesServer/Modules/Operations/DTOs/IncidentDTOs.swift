import Vapor

struct CreateIncidentDTO: Content {
    let title: String
    let severity: String
    let details: String?
}

struct UpdateIncidentStatusDTO: Content {
    let status: String
}
