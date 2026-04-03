import Vapor

func operationsRoutes(_ app: Application) throws {
    let incidents = app.grouped(PermissionMiddleware(requiredPermission: "incident.manage"))
    let deployments = app.grouped(PermissionMiddleware(requiredPermission: "deployment.manage"))

    try incidents.register(collection: IncidentController())
    try deployments.register(collection: DeploymentController())
}
