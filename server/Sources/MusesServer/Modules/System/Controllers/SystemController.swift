import Vapor

struct SystemController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let system = routes.grouped("system")
        system.get("version-gate", use: versionGate)
    }

    func versionGate(req: Request) async throws -> VersionGateResponseDTO {
        VersionGateResponseDTO(
            minimumRequiredVersion: AppConfig.System.minimumClientVersion,
            latestVersion: AppConfig.System.latestClientVersion,
            forceUpdate: AppConfig.System.isForceUpdateEnabled
        )
    }
}
