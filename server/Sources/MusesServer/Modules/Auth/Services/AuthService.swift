import Foundation // Needed for whitespace trimming, UUID handling, and general Swift value behavior used during login processing.
import Fluent // Needed for Fluent queries and persistence of User and Session models.
import Vapor // Needed for Request and Abort so service can use request-scoped dependencies and HTTP-friendly failures.

/// Service responsible for core authentication entry behavior.
///
/// After the verification split, this service owns:
/// - login credential verification
/// - decision of whether verification is required
/// - direct session issuance for already-verified users
///
/// Verification-specific behavior stays in `VerificationService`.
struct AuthService { // Stateless namespace-style service is appropriate because logic is request-scoped and no mutable shared state is stored.

    // MARK: - LOGIN

    /// Attempts login using username + password.
    ///
    /// Behavior:
    /// - invalid credentials => unauthorized
    /// - valid credentials + unverified email => send email code and return verificationRequired + verificationType
    /// - valid credentials + unverified phone => send phone code and return verificationRequired + verificationType
    /// - fully verified user => issue session immediately
    static func login( // Static function is appropriate because the service is acting as a stateless orchestration layer.
        request: LoginRequestDTO, // DTO is the untrusted boundary payload decoded from the HTTP request body.
        req: Request // Full request is passed so downstream services can use req.db and req.client consistently.
    ) async throws -> LoginResponseDTO { // Returns a DTO describing either completed login or required next verification step.

        let db = req.db // Capture the request-scoped database handle once so all DB work uses the same request context.

        // MARK: Input sanitization

        let rawUsername = request.username // Read the raw username from the DTO because client input is always untrusted.
        let rawPassword = request.password // Read the raw password from the DTO because boundary input must be sanitized before use.

        let username = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so copied usernames do not fail unexpectedly.
        let password = rawPassword.trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so copied passwords behave consistently with current credential policy.

        guard username.isEmpty == false else { // Reject empty usernames early to avoid unnecessary database work and ambiguous auth behavior.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic error prevents leaking which field was wrong.
        }

        guard password.isEmpty == false else { // Reject empty passwords before any hashing work occurs.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Same generic error reduces credential-enumeration risk.
        }

        let normalizedUsername = username.lowercased() // Normalize username to enforce the lowercase username policy and stable database lookups.

        // MARK: Fetch user

        guard let user = try await User.query(on: db) // Query the user table through Fluent using the normalized username.
            .filter(\.$username == normalizedUsername) // Restrict lookup to the exact normalized username.
            .first() else { // Missing user is intentionally handled the same as wrong password.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic unauthorized prevents account enumeration.
        }

        // MARK: Verify password

        let passwordMatches = try PasswordHasher.verify( // Use centralized password verification so hashing policy remains consistent across the app.
            plaintext: password, // Compare the sanitized password input.
            hash: user.passwordHash // Compare against the persisted password hash from the user record.
        )

        guard passwordMatches else { // Stop login immediately if the password does not match.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Same generic error avoids telling an attacker which part failed.
        }

        // MARK: Ensure persisted identity exists

        guard let userId = user.id else { // Fluent models may exist transiently without IDs, so persisted identity must be verified defensively.
            throw Abort(.internalServerError, reason: "User record missing id.") // Internal server error reflects corrupt or incomplete persisted state.
        }

        // MARK: Verification gate — email first

        if user.emailVerified == false { // Email is checked first so the client can deterministically route into the email verification module when needed.

            guard let email = user.email else { // Verification requires a real delivery destination, so missing email is invalid persisted state.
                throw Abort(.internalServerError, reason: "User email missing.") // Server-side integrity issue because the user should not be in this state.
            }

            try await VerificationService.generateVerificationCode( // Delegate code generation and delivery to the dedicated verification service.
                userID: userId, // Bind the verification code to the authenticated user account.
                destination: email, // Deliver the code to the stored email destination.
                type: "email", // Explicit channel type keeps the multi-channel design extensible and deterministic.
                req: req // Pass the request through so the verification service can use request-scoped dependencies.
            )

            return LoginResponseDTO( // Return verification-required response so the client routes into email verification instead of the main app.
                userId: userId, // The client needs the user ID for follow-up verification requests.
                token: nil, // No session token is issued until verification succeeds.
                verificationRequired: true, // Explicit flag keeps client auth-state handling deterministic.
                verificationType: "email" // This tells the iOS app exactly which verification screen to show next.
            )
        }

        // MARK: Verification gate — phone second

        if user.phoneVerified == false { // Phone is checked after email so the system can support both channels in a stable order.

            guard let phone = user.phone else { // Verification requires a real phone destination, so missing phone is invalid persisted state.
                throw Abort(.internalServerError, reason: "User phone missing.") // Server-side integrity issue because the user should not be in this state.
            }

            try await VerificationService.generateVerificationCode( // Delegate code generation and delivery to the dedicated verification service.
                userID: userId, // Bind the verification code to the authenticated user account.
                destination: phone, // Deliver the code to the stored phone destination.
                type: "phone", // Explicit channel type tells the verification service to use SMS delivery.
                req: req // Pass the request through so the verification service can use request-scoped dependencies.
            )

            return LoginResponseDTO( // Return verification-required response so the client routes into phone verification instead of the main app.
                userId: userId, // The client needs the user ID for follow-up verification requests.
                token: nil, // No session token is issued until verification succeeds.
                verificationRequired: true, // Explicit flag keeps client auth-state handling deterministic.
                verificationType: "phone" // This tells the iOS app exactly which verification screen to show next.
            )
        }

        // MARK: Create direct verified session

        let token = try TokenGenerator.makeSessionToken() // Generate an opaque session token for authenticated requests.
        let expiresAt = TokenGenerator.defaultExpiry() // Use centralized expiry policy so all sessions follow the same lifetime rules.

        let session = Session( // Build the session model representing this authenticated login.
            userID: userId, // Associate the session with the authenticated user.
            token: token, // Persist the generated token so middleware can resolve future requests.
            expiresAt: expiresAt // Persist expiry so the server can enforce session lifetime authoritatively.
        )

        try await session.save(on: db) // Save the session before returning the token so the client can begin using it immediately.

        return LoginResponseDTO( // Return successful login response for a fully verified user.
            userId: userId, // Provide the user ID for client-side authenticated state.
            token: token, // Provide the issued session token for subsequent authenticated requests.
            verificationRequired: false, // Fully verified user can enter the app immediately.
            verificationType: nil // No verification screen is needed because login is complete.
        )
    }
}