import Fluent
import Vapor

func routes(_ app: Application) throws {
    try registerPublicRoutes(on: app)
    try registerAuthenticatedRoutes(on: app)
}

private func registerPublicRoutes(on app: Application) throws {
    app.get { req async throws in
        try await req.view.render("index", ["title": "Hello Vapor!"])
    }
    app.get("hello") { _ async -> String in "Hello, world!" }

    try app.register(collection: AuthController())
    try app.register(collection: MediaController()) // Presigned upload URL generation for direct-to-S3 client uploads.
    try app.register(collection: TelemetryController())
    try app.register(collection: SystemController())
    try healthRoutes(app)
}

private func registerAuthenticatedRoutes(on app: Application) throws {
    let authenticated = app.grouped(AuthGuardMiddleware())
    try operationsRoutes(authenticated)
    try complianceRoutes(authenticated)
    try profileRoutes(authenticated)
}
