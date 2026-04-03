import Vapor

struct ComplianceController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let compliance = routes.grouped("compliance")
        compliance.get("status", use: status)
        compliance.get("evidence", use: evidence)
        compliance.post("retention", "run", use: runRetention)
        compliance.post("retention", "dry-run", use: dryRunRetention)
    }

    func status(req: Request) async throws -> ComplianceSnapshotDTO {
        try await ComplianceMonitorService.snapshot(req: req)
    }

    func evidence(req: Request) async throws -> ComplianceEvidenceResponseDTO {
        try await ComplianceEvidenceService.gather(req: req)
    }

    func runRetention(req: Request) async throws -> RetentionRunResultDTO {
        try await DataRetentionService.run(req: req, dryRun: false)
    }

    func dryRunRetention(req: Request) async throws -> RetentionRunResultDTO {
        try await DataRetentionService.run(req: req, dryRun: true)
    }
}
