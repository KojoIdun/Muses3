import Foundation
import Vapor

enum ServerErrorClassification: String, Codable {
    case validation, unauthorized, forbidden, notFound, conflict, rateLimited, infrastructure, internal
}

struct ServerErrorEnvelope: Content {
    let errorID: String
    let fingerprint: String
    let classification: ServerErrorClassification
    let message: String
    let requestID: String
    let traceID: String
    let status: HTTPStatus
}

struct AppError: Error, Content {
    let classification: ServerErrorClassification
    let reason: String
    let status: HTTPStatus
    let metadata: [String: String]

    init(_ classification: ServerErrorClassification, reason: String, status: HTTPStatus, metadata: [String: String] = [:]) {
        self.classification = classification
        self.reason = reason
        self.status = status
        self.metadata = metadata
    }
}
