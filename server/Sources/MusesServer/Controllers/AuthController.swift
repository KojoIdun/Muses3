import Fluent // Needed because controller calls services that query the database through Fluent
import Vapor // Needed for `RouteCollection`, `Request`, and HTTP response handling

/// Controller responsible for authentication endpoints.
/// Controllers should stay thin: decode input, call service, return DTOs.
struct AuthController: RouteCollection { // RouteCollection lets us group routes under a common path

    /// Registers all auth routes under `/auth`.
    func boot(routes: any RoutesBuilder) throws { // Vapor calls this to attach endpoints to the router

        let auth = routes.grouped("auth") // Groups routes under the /auth path prefix

        // POST /auth/login
        // This endpoint performs login using username + password.
        // It returns userId + token so the iOS app can store credentials.
        auth.post("login", use: login) // Maps POST /auth/login to `login(req:)`
    }

    /// Handles POST /auth/login.
    /// - Important: This uses DTOs for the network boundary and never returns database models directly.
    func login(req: Request) async throws -> LoginResponseDTO { // Returns a DTO that Vapor encodes as JSON

        // Decode request JSON into the request DTO.
        // This is untrusted input, so AuthService will sanitize and validate again.
        let body = try req.content.decode(LoginRequestDTO.self) // Decoding can throw on malformed JSON

        // Call the service which contains all business logic.
        // We pass req.db so the service can query Postgres using Fluent.
        let response = try await AuthService.login(request: body, db: req.db) // Performs bcrypt verify + session creation

        // Return the response DTO. Vapor encodes it to JSON automatically.
        return response // Contains userId + token
    }
}