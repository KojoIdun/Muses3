import Vapor

struct CreateDeploymentRecordDTO: Content {
    let version: String
    let environment: String
    let notes: String?
}
