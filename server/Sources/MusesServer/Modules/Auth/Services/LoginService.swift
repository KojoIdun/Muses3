import Foundation // Needed for string trimming and normalization used during login input sanitization.
import Fluent // Needed for database queries and session persistence during login.
import Vapor // Needed for Request, Abort, and request-scoped service access during login.


/// Lightweight projection of the `users` table used by login.
///
/// Why this exists:
/// - the full `User` model includes onboarding columns that may be absent
///   in environments where the latest migration has not been applied yet,
/// - login only needs a small subset of columns,
/// - selecting only required login columns avoids SQL failures caused by
///   unrelated schema drift.
private final class LoginUserRecord: Model {

    static let schema = "users"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "username")
    var username: String

    @OptionalField(key: "email")
    var email: String?

    @OptionalField(key: "phone")
    var phone: String?

    @Field(key: "password_hash")
    var passwordHash: String

    @Field(key: "phone_verified")
    var phoneVerified: Bool

    @Field(key: "email_verified")
    var emailVerified: Bool

    init() {}
}

extension LoginUserRecord: @unchecked Sendable {}

/// Legacy projection of `users` for databases that predate verification columns.
///
/// This fallback keeps login functional in partially migrated environments.
private final class LegacyLoginUserRecord: Model {

    static let schema = "users"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "username")
    var username: String

    @OptionalField(key: "email")
    var email: String?

    @OptionalField(key: "phone")
    var phone: String?

    @Field(key: "password_hash")
    var passwordHash: String

    init() {}
}

extension LegacyLoginUserRecord: @unchecked Sendable {}

/// Login-only user snapshot so login logic is independent from ORM model shape.
private struct LoginUserSnapshot: Sendable {
    let id: UUID
    let email: String?
    let phone: String?
    let passwordHash: String
    let emailVerified: Bool
    let phoneVerified: Bool
}

/// Service responsible only for credential-based login entry.
///
/// This service owns:
/// - login input sanitization
/// - user lookup by normalized username
/// - password verification
/// - decision of whether verification is still required
/// - immediate session issuance when verification is already complete
///
/// It intentionally does not own:
/// - signup draft creation
/// - signup username reservation
/// - signup password persistence
struct LoginService { // Stateless namespace-style service is appropriate because all work is request-scoped.

    /// Fetches the user record required for login while tolerating legacy DB schemas.
    private static func fetchUserSnapshot(
        normalizedUsername: String,
        db: any Database
    ) async throws -> LoginUserSnapshot? {

        do {
            guard let user = try await LoginUserRecord.query(on: db)
                .filter(\.$username == normalizedUsername)
                .first()
            else {
                return nil
            }

            guard let id = user.id else {
                throw Abort(.internalServerError, reason: "User record missing id.")
            }

            return LoginUserSnapshot(
                id: id,
                email: user.email,
                phone: user.phone,
                passwordHash: user.passwordHash,
                emailVerified: user.emailVerified,
                phoneVerified: user.phoneVerified
            )
        } catch {

            let debugDescription = String(reflecting: error)
            let isMissingColumnError =
                debugDescription.localizedCaseInsensitiveContains("column")
                && debugDescription.localizedCaseInsensitiveContains("does not exist")

            guard isMissingColumnError else {
                throw error
            }

            guard let legacyUser = try await LegacyLoginUserRecord.query(on: db)
                .filter(\.$username == normalizedUsername)
                .first()
            else {
                return nil
            }

            guard let id = legacyUser.id else {
                throw Abort(.internalServerError, reason: "User record missing id.")
            }

            return LoginUserSnapshot(
                id: id,
                email: legacyUser.email,
                phone: legacyUser.phone,
                passwordHash: legacyUser.passwordHash,
                emailVerified: true,
                phoneVerified: true
            )
        }
    }

    // MARK: - Login

    /// Attempts login using username + password.
    ///
    /// Behavior:
    /// - invalid credentials => unauthorized
    /// - exactly one available unverified channel => send code on that channel and return verificationRequired + verificationType
    /// - multiple available unverified channels => return verificationRequired + availableVerificationTypes, but do NOT send a code yet
    /// - no verification needed => issue session immediately
    static func login(
        request: LoginRequestDTO, // Typed DTO decoded by the controller so boundary input is explicit and testable.
        req: Request // Request is needed for request-scoped database access and dependent service usage.
    ) async throws -> LoginResponseDTO { // Returns the same typed login response DTO currently consumed by the client.

        let db = req.db // Capture request-scoped database handle once so all DB work stays in the same request context.

        // MARK: - Input sanitization

        let rawUsername = request.username // Read raw username because boundary input is always untrusted.
        let rawPassword = request.password // Read raw password because boundary input must be sanitized before use.

        let username = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so copied usernames do not fail unexpectedly.
        let password = rawPassword.trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so copied passwords behave consistently with current credential policy.

        guard username.isEmpty == false else { // Reject empty username before any database work.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic error avoids leaking which field failed.
        }

        guard password.isEmpty == false else { // Reject empty password before any hash comparison work.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic error reduces credential-enumeration risk.
        }

        let normalizedUsername = username.lowercased() // Normalize username to keep database lookups stable and aligned with your lowercase username policy.

        // MARK: - Fetch user

        guard let user = try await fetchUserSnapshot(
            normalizedUsername: normalizedUsername,
            db: db
        ) else { // Missing user is intentionally handled the same as wrong password.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic unauthorized prevents account enumeration.
        }

        // MARK: - Verify password

        let passwordMatches = try PasswordHasher.verify( // Use centralized password verification so hashing policy stays consistent across the app.
            plaintext: password, // Compare the sanitized password input.
            hash: user.passwordHash // Compare against the persisted password hash.
        )

        guard passwordMatches else { // Stop login immediately if the password does not match.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Same generic error avoids telling attackers which part failed.
        }

        // MARK: - Ensure persisted identity exists

        let userId = user.id // Persisted user identity must exist before any session or verification work can continue.

        // MARK: - Determine available verification channels

        var availableVerificationTypes: [String] = [] // Collect every currently usable unverified verification channel for this user.

        if let email = user.email, email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false, user.emailVerified == false {
            availableVerificationTypes.append("email") // Email is available because the user has a non-empty email and it is not yet verified.
        }

        if let phone = user.phone, phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false, user.phoneVerified == false {
            availableVerificationTypes.append("phone") // Phone is available because the user has a non-empty phone and it is not yet verified.
        }

        // MARK: - Multiple channels available → user must choose

        if availableVerificationTypes.count > 1 { // If more than one channel is available, the client must ask the user which one they want to verify with.

            return LoginResponseDTO(
                userId: userId, // Client needs the user ID so the next step can start verification for the selected channel.
                token: nil, // No session token is issued until verification completes.
                verificationRequired: true, // Login is blocked on verification.
                verificationType: nil, // No single channel is chosen yet because the user must choose first.
                availableVerificationTypes: availableVerificationTypes // Provide the full set of currently available verification methods.
            )
        }

        // MARK: - Exactly one channel available → auto-start verification

        if availableVerificationTypes.count == 1 { // If exactly one channel exists, the user should not be forced to choose.

            let chosenType = availableVerificationTypes[0] // The only available channel becomes the authoritative next verification step.

            if chosenType == "email" { // Auto-start email verification when email is the only valid unverified channel.

                guard let email = user.email?.trimmingCharacters(in: .whitespacesAndNewlines), email.isEmpty == false else {
                    throw Abort(.internalServerError, reason: "User email missing.") // Defensive integrity check in case persisted state drifted.
                }

                try await VerificationService.generateVerificationCode(
                    userID: userId, // Bind the verification code to the authenticated user account.
                    destination: email, // Deliver the code to the stored email destination.
                    type: "email", // Explicit channel keeps multi-channel logic deterministic.
                    req: req // Pass request through so verification service can use request-scoped dependencies.
                )
            }

            if chosenType == "phone" { // Auto-start phone verification when phone is the only valid unverified channel.

                guard let phone = user.phone?.trimmingCharacters(in: .whitespacesAndNewlines), phone.isEmpty == false else {
                    throw Abort(.internalServerError, reason: "User phone missing.") // Defensive integrity check in case persisted state drifted.
                }

                try await VerificationService.generateVerificationCode(
                    userID: userId, // Bind the verification code to the authenticated user account.
                    destination: phone, // Deliver the code to the stored phone destination.
                    type: "phone", // Explicit channel tells the verification service to use SMS delivery.
                    req: req // Pass request through so verification service can use request-scoped dependencies.
                )
            }

            return LoginResponseDTO(
                userId: userId, // Client needs the user ID for follow-up verification requests.
                token: nil, // No session token is issued until verification succeeds.
                verificationRequired: true, // Explicit flag keeps client auth-state handling deterministic.
                verificationType: chosenType, // Tell the client exactly which verification screen to show next.
                availableVerificationTypes: nil // Nil because there is no choice to present.
            )
        }

        // MARK: - No verification needed → create session

        let token = try TokenGenerator.makeSessionToken() // Generate an opaque session token for authenticated requests.
        let expiresAt = TokenGenerator.defaultExpiry() // Use centralized expiry policy so all sessions follow the same lifetime rules.

        let session = Session(
            userID: userId, // Associate the session with the authenticated user.
            token: token, // Persist the generated token so middleware can resolve future requests.
            expiresAt: expiresAt // Persist expiry so the server can enforce session lifetime authoritatively.
        )

        try await session.save(on: db) // Save the session before returning the token so the client can begin using it immediately.

        return LoginResponseDTO(
            userId: userId, // Provide the user ID for client-side authenticated state.
            token: token, // Provide the issued session token for subsequent authenticated requests.
            verificationRequired: false, // Fully verified user can enter the app immediately.
            verificationType: nil, // No verification screen is needed because login is complete.
            availableVerificationTypes: nil // Nil because no verification choice is needed.
        )
    }
}
