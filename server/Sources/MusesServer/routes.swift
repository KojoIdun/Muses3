import Fluent // Needed for database integrations used by route handlers/controllers
import Vapor // Needed for Application routing and Vapor HTTP types

/// Registers all routes for the server.
/// We keep routes centralized so the API surface is easy to audit and maintain.
func routes(_ app: Application) throws { // Vapor calls this during startup from configure.swift

    // MARK: - Basic health / sanity routes (safe to keep)

    /// Root route used by the default Leaf template.
    /// Keeping this does not affect the JSON API and is useful for a quick "server is up" check.
    app.get { req async throws in // Handles GET /
        try await req.view.render("index", ["title": "Hello Vapor!"]) // Renders the Leaf view if present
    }

    /// Simple string route useful for confirming the server is running.
    app.get("hello") { _ async -> String in // Handles GET /hello
        "Hello, world!" // Minimal response for quick debugging
    }

    app.get("hash") { req -> String in
    try Bcrypt.hash("test123")
}

    // MARK: - API routes (Muses)

    /// Auth routes for login / registration / verification / password reset.
    /// This replaces the template TodoController so we don't ship unused sample code.
    try app.register(collection: AuthController()) // Registers POST /auth/login (and future auth endpoints)
}