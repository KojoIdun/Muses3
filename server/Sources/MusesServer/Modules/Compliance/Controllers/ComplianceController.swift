import Vapor

struct ComplianceController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let compliance = routes.grouped("compliance")
        compliance.get("status", use: status)
        compliance.post("retention", "run", use: runRetention)
    }

    func status(req: Request) async throws -> ComplianceSnapshotDTO {
        try await ComplianceMonitorService.snapshot(req: req)
    }

    func runRetention(req: Request) async throws -> RetentionRunResultDTO {
        try await DataRetentionService.run(req: req)
    }
}
