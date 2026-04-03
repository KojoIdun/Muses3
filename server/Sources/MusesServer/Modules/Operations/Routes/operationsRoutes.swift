import Vapor

func operationsRoutes(_ app: Application) throws {
    let protected = app.grouped(PermissionMiddleware(requiredPermission: "system.admin"))
    try protected.register(collection: IncidentController())
    try protected.register(collection: DeploymentController())
}
