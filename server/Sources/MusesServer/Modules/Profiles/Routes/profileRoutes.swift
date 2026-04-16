import Vapor

/// Registers all profile-related routes.
/// All routes are mounted within the authenticated route group so AuthGuardMiddleware is applied.
func profileRoutes(_ routes: any RoutesBuilder) throws {
    try routes.register(collection: OwnerProfileController())
}
