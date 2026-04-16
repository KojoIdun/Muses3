import Foundation

struct VersionGateResponseDTO: Decodable, Sendable {
    let minimumRequiredVersion: String
    let latestVersion: String
    let forceUpdate: Bool
}
