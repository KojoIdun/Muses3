import Vapor

func operationsRoutes(_ routes: any RoutesBuilder) throws {
    let incidents = routes.grouped(PermissionMiddleware(requiredPermission: "incident.manage"))
    let deployments = routes.grouped(PermissionMiddleware(requiredPermission: "deployment.manage"))

    try incidents.register(collection: IncidentController())
    try deployments.register(collection: DeploymentController())
}
