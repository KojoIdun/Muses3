import Fluent
import Vapor

func routes(_ app: Application) throws {
    app.get { req async throws in
        try await req.view.render("index", ["title": "Hello Vapor!"])
    }

    app.get("hello") { _ async -> String in "Hello, world!" }

    try app.register(collection: AuthController())
    try app.register(collection: TelemetryController())
    try healthRoutes(app)
    try operationsRoutes(app)
    try complianceRoutes(app)
}
