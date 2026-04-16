import Vapor

struct VersionGateResponseDTO: Content, Sendable {
    let minimumRequiredVersion: String
    let latestVersion: String
    let forceUpdate: Bool
}
