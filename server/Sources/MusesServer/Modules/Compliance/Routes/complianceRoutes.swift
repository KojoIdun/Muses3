import Vapor

func complianceRoutes(_ routes: any RoutesBuilder) throws {
    let protected = routes.grouped(PermissionMiddleware(requiredPermission: "compliance.view"))
    try protected.register(collection: ComplianceController())
}
