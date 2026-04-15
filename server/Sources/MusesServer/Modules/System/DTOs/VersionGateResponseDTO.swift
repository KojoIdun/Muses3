import Vapor

/// Response payload for GET /system/version-gate.
struct VersionGateResponseDTO: Content, Sendable {
    /// The oldest iOS app version the server will serve.
    let minimumRequiredVersion: String
    /// The current recommended iOS app version.
    let latestVersion: String
    /// When true the client must update before it can use the app.
    let forceUpdate: Bool
}
