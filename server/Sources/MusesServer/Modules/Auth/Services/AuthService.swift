import Foundation // Needed for whitespace trimming, UUID handling, and other core Swift value behavior used during login processing.
import Fluent // Needed for Fluent queries and persistence of User and Session models.
import Vapor // Needed for Request and Abort so service can use request-scoped dependencies and HTTP-friendly failures.

/// Service responsible for core authentication entry behavior.
///
/// After the verification split, this service now owns:
/// - login credential verification
/// - decision of whether verification is required
/// - direct session issuance for already-verified users
///
/// Verification-specific behavior now lives in `VerificationService`.
struct AuthService { // Stateless namespace-style service is appropriate because logic is request-scoped and no internal mutable state is stored.

    // MARK: - LOGIN

    /// Attempts login using username + password.
    ///
    /// Behavior:
    /// - invalid credentials => unauthorized
    /// - valid credentials + unverified email => send code through VerificationService and return verificationRequired
    /// - valid credentials + verified email => issue session immediately
    static func login( // Static function is appropriate because service currently acts as a stateless orchestration layer.
        request: LoginRequestDTO, // DTO is untrusted boundary input decoded from HTTP request body.
        req: Request // Full request is passed so downstream services can use req.db and req.client consistently.
    ) async throws -> LoginResponseDTO { // Returns login response indicating either completed login or required verification step.

        let db = req.db // Capture request-scoped database handle once so all DB work uses the same request context.

        // MARK: Input sanitization

        let rawUsername = request.username // Read raw username from DTO because client payloads are always untrusted.
        let rawPassword = request.password // Read raw password from DTO because client payloads must be sanitized before use.

        let username = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines) // Trim invisible surrounding whitespace so copied usernames do not fail unexpectedly.
        let password = rawPassword.trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so copied passwords behave consistently with your chosen credential policy.

        guard username.isEmpty == false else { // Reject empty username early to avoid unnecessary database work and ambiguous auth behavior.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic error prevents leaking which field was wrong.
        }

        guard password.isEmpty == false else { // Reject empty password before any hash work occurs.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Same generic error reduces credential-enumeration risk.
        }

        let normalizedUsername = username.lowercased() // Normalize username to enforce your lowercase username policy and stable database lookups.

        // MARK: Fetch user

        guard let user = try await User.query(on: db) // Query user table through Fluent using the normalized username.
            .filter(\.$username == normalizedUsername) // Restrict lookup to exact normalized username.
            .first() else { // Missing user is intentionally handled the same as wrong password.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic unauthorized prevents account enumeration.
        }

        // MARK: Verify password

        let passwordMatches = try PasswordHasher.verify( // Use centralized password-hashing utility so password policy remains consistent across app.
            plaintext: password, // Compare sanitized password input.
            hash: user.passwordHash // Compare against persisted password hash from the user record.
        )

        guard passwordMatches else { // Stop login immediately if password does not match.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Same generic error avoids telling attacker which part failed.
        }

        // MARK: Ensure persisted identity exists

        guard let userId = user.id else { // Fluent models may exist transiently without IDs, so persisted identity must be verified defensively.
            throw Abort(.internalServerError, reason: "User record missing id.") // Internal server error reflects corrupt or incomplete persisted state.
        }

        // MARK: Verification gate

        if user.emailVerified == false { // Unverified users must not receive a session token yet because verification is a security boundary.

            guard let email = user.email else { // Verification requires a real delivery destination, so missing email must be treated as invalid persisted state.
                throw Abort(.internalServerError, reason: "User email missing.") // Server-side integrity issue because user should not be in this state.
            }

            try await VerificationService.generateVerificationCode( // Delegate verification issuance to dedicated verification service.
                userID: userId, // Bind verification code to authenticated user account.
                destination: email, // Deliver code to stored email destination.
                type: "email", // Explicit channel type keeps multi-channel design extensible.
                req: req // Pass request through so verification service can use request-scoped dependencies.
            )

            return LoginResponseDTO( // Return verification-required response so client routes into verification UI instead of main app.
                userId: userId, // Client needs user ID for follow-up verification requests.
                token: nil, // No session token is issued until verification succeeds.
                verificationRequired: true // Explicit flag keeps client auth-state handling deterministic.
            )
        }

        // MARK: Create direct verified session

        let token = try TokenGenerator.makeSessionToken() // Generate opaque session token for authenticated requests.
        let expiresAt = TokenGenerator.defaultExpiry() // Use centralized expiry policy so all sessions follow same lifetime rules.

        let session = Session( // Build session model that will represent this authenticated login.
            userID: userId, // Associate session with the authenticated user.
            token: token, // Persist token so middleware can resolve future requests.
            expiresAt: expiresAt // Persist expiry so server can enforce session lifetime.
        )

        try await session.save(on: db) // Save session before returning token so client can begin using token immediately.

        return LoginResponseDTO( // Return successful login response for already-verified users.
            userId: userId, // Provide user ID for client-side authenticated state.
            token: token, // Provide issued session token for subsequent authenticated requests.
            verificationRequired: false // Verified user can enter the app immediately.
        )
    }
}