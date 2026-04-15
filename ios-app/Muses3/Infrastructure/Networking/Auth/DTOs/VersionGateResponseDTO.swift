import Foundation

/// Response payload from GET /system/version-gate.
struct VersionGateResponseDTO: Decodable, Sendable {
    /// The oldest app version the server will serve.
    let minimumRequiredVersion: String
    /// The current recommended app version.
    let latestVersion: String
    /// When true, the client must update before the app can be used.
    let forceUpdate: Bool
}
