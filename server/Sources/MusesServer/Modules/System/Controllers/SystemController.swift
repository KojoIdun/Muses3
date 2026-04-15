import Vapor

/// Lightweight controller for system-level endpoints that do not belong to a feature module.
struct SystemController: RouteCollection {

    func boot(routes: any RoutesBuilder) throws {
        let system = routes.grouped("system")
        system.get("version-gate", use: versionGate)
    }

    /// GET /system/version-gate
    /// Returns the minimum required client version and whether a forced update is active.
    /// Clients should call this on every cold start and after long backgrounds.
    func versionGate(req: Request) async throws -> VersionGateResponseDTO {
        VersionGateResponseDTO(
            minimumRequiredVersion: AppConfig.System.minimumClientVersion,
            latestVersion: AppConfig.System.latestClientVersion,
            forceUpdate: AppConfig.System.isForceUpdateEnabled
        )
    }
}
