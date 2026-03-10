import Fluent // Required because some route handlers may interact with the database through Fluent.
import Vapor // Required for Application routing, HTTP request/response handling, and middleware integration.

/// Registers all routes for the server.
/// Vapor calls this during startup from configure.swift.
/// This file should stay small and only wire endpoints to controllers.
func routes(_ app: Application) throws {

    // MARK: - Basic health / sanity routes

    /// Root route used by the default Leaf template.
    /// Useful for quickly verifying the server is running.
    app.get { req async throws in
        try await req.view.render(
            "index",
            ["title": "Hello Vapor!"]
        )
    }

    /// Simple test endpoint confirming server availability.
    app.get("hello") { _ async -> String in
        "Hello, world!"
    }
    

    // MARK: - Auth Routes

    /// Registers all authentication endpoints defined in AuthController.
    /// AuthController itself defines the "/auth" route group.
    ///
    /// Current endpoints:
    /// POST /auth/login
    /// POST /auth/verify
    /// POST /auth/resend
    /// POST /auth/signup/start
    /// POST /auth/signup/verify
    /// POST auth/signup/username/check
    
    /// Keeping route registration centralized here ensures the API
    /// surface remains easy to audit.
    try app.register(collection: AuthController())
}