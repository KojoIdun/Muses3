import Vapor

func healthRoutes(_ app: Application) throws {
    try app.register(collection: HealthController())
}
