import Vapor

func complianceRoutes(_ app: Application) throws {
    let protected = app.grouped(PermissionMiddleware(requiredPermission: "compliance.view"))
    try protected.register(collection: ComplianceController())
}
