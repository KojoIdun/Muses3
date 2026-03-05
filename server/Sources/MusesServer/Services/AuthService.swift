import Foundation // Needed for Date operations and string trimming
import Fluent // Needed for database queries using Fluent models
import Vapor // Needed for Abort errors and HTTP-friendly failure handling

/// Business logic for authentication.
/// Controllers should be thin and delegate all auth decisions to this service.
/// This design keeps HTTP concerns out of business rules.
struct AuthService {

    /// Attempts login using username + password.
    /// - Parameters:
    ///   - request: The validated-but-still-untrusted network DTO.
    ///   - db: Database handle provided by Vapor for the current request.
    /// - Returns: LoginResponseDTO containing userId + issued token.
    static func login(request: LoginRequestDTO, db: any Database) async throws -> LoginResponseDTO {

        // MARK: - Input sanitization
        // We sanitize here because network input is always untrusted.
        // Even if iOS validates, other clients can hit the API directly.
        let rawUsername = request.username // Capture raw input for consistency checks below
        let rawPassword = request.password // Capture raw input so we can validate before bcrypt work

        let username = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines) // Removes accidental spaces/newlines
        let password = rawPassword.trimmingCharacters(in: .whitespacesAndNewlines) // Removes accidental spaces/newlines

        // MARK: - Basic validation
        // Keep errors generic to avoid leaking whether a username exists (security best practice).
        guard username.isEmpty == false else { // Empty username should never proceed
            throw Abort(.unauthorized, reason: "No Username") // Generic auth failure
        }

        guard password.isEmpty == false else { // Empty password should never proceed
            throw Abort(.unauthorized, reason: "No Password") // Generic auth failure
        }

        // MARK: - Normalize username
        // iOS is already lowercasing, but we enforce server-side normalization anyway.
        // This prevents inconsistent logins if another client forgets to normalize.
        let normalizedUsername = username.lowercased() // Server-enforced normalization to match your app rule

        // MARK: - Fetch user
        // We query the database for the user by normalized username.
        // If not found, we still return a generic "Invalid credentials."
        guard let user = try await User.query(on: db)
            .filter(\.$username == normalizedUsername) // Uses Fluent keypath query builder
            .first() else { // No user found
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic auth failure
        }

        // MARK: - Verify password using bcrypt
        // PasswordHasher centralizes bcrypt usage so behavior stays consistent.
        let passwordMatches = try PasswordHasher.verify(plaintext: password, hash: user.passwordHash) // bcrypt verification
        guard passwordMatches else { // Wrong password
            throw Abort(.unauthorized, reason: "Wrong Password") // Generic auth failure
        }

        // MARK: - Create session token
        // We generate an opaque token and store it server-side.
        // This is scalable and avoids JWT complexity in this slice.
        let token = try TokenGenerator.makeSessionToken() // Secure random token
        let expiresAt = TokenGenerator.defaultExpiry() // Default session lifetime policy

        // MARK: - Persist session row
        // We create a Session row tied to the user ID.
        // This is how we later authenticate subsequent requests via token lookup.
        guard let userId = user.id else { // If user row exists, id should be present; guard prevents crash
            throw Abort(.internalServerError, reason: "User record missing id.") // Server data integrity issue
        }

        let session = Session(
            userID: userId, // Foreign key relationship
            token: token, // Token returned to client
            expiresAt: expiresAt // Expiry enforcement
        )

        try await session.save(on: db) // Writes the session row to Postgres

        // MARK: - Return DTO
        // We return only what the client needs: userId + token.
        // We do NOT return passwordHash or internal fields.
        return LoginResponseDTO(
            userId: userId, // Authenticated identity
            token: token // Credential for future API calls
        )
    }
}