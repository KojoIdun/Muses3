import Foundation // Needed for string trimming and normalization used during login input sanitization.
import Fluent // Needed for database queries and session persistence during login.
import Vapor // Needed for Request, Abort, and request-scoped service access during login.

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
            try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user_identifier", targetID: AuditRedaction.hash(rawUsername) ?? "unknown", result: "failure", reasonCode: "empty_username", metadata: AuditRedaction.sanitize(["identifier": rawUsername])), on: req)
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic error avoids leaking which field failed.
        }

        guard password.isEmpty == false else { // Reject empty password before any hash comparison work.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user_identifier", targetID: AuditRedaction.hash(rawUsername) ?? "unknown", result: "failure", reasonCode: "empty_password", metadata: AuditRedaction.sanitize(["identifier": rawUsername])), on: req)
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic error reduces credential-enumeration risk.
        }

        let stableLocale = Locale(identifier: "en_US_POSIX") // Stable locale avoids language-specific casing behavior drift when normalizing identifiers.
        let normalizedIdentifier = username.lowercased(with: stableLocale) // Canonicalize identifier once so every lookup path uses the same value.
        let digitsOnlyIdentifier = normalizedIdentifier.filter(\.isNumber) // Phone lookup path uses digits-only normalization to match persisted phone shape.

        // MARK: - Fetch user

        let userByUsername = try await bestEffortUsernameLookup( // Use best-effort lookup so legacy schemas missing `users.username` do not hard-fail login.
            on: db,
            username: normalizedIdentifier
        )

        let userByEmail: User?
        if userByUsername == nil, normalizedIdentifier.contains("@") { // Only attempt email lookup when the identifier shape looks like an email.
            userByEmail = try await bestEffortEmailLookup( // Use best-effort lookup so legacy schemas missing `users.email` do not hard-fail login.
                on: db,
                email: normalizedIdentifier
            )
        } else {
            userByEmail = nil
        }

        let userByPhone: User?
        if userByUsername == nil, userByEmail == nil, digitsOnlyIdentifier.isEmpty == false { // Only attempt phone lookup when no prior match exists and a numeric candidate is available.
            userByPhone = try await bestEffortPhoneLookup( // Use best-effort lookup so legacy schemas missing `users.phone` do not hard-fail login.
                on: db,
                phone: digitsOnlyIdentifier
            )
        } else {
            userByPhone = nil
        }

        guard let user = userByUsername ?? userByEmail ?? userByPhone else { // Missing user should produce a dedicated not-found message for identifier errors.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user_identifier", targetID: AuditRedaction.hash(normalizedIdentifier) ?? "unknown", result: "failure", reasonCode: "account_not_found", metadata: AuditRedaction.sanitize(["identifier": normalizedIdentifier])), on: req)
            throw Abort(.notFound, reason: "No account found for that username, email, or phone.")
        }

        // MARK: - Verify password

        let passwordMatches = try PasswordHasher.verify( // Use centralized password verification so hashing policy stays consistent across the app.
            plaintext: password, // Compare the sanitized password input.
            hash: user.passwordHash // Compare against the persisted password hash.
        )

        guard passwordMatches else { // Stop login immediately if the password does not match.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user", targetID: user.requireID().uuidString, result: "failure", actorUserID: user.id, actorType: "user", reasonCode: "invalid_password", metadata: AuditRedaction.sanitize(["identifier": normalizedIdentifier])), on: req)
            throw Abort(.unauthorized, reason: "Incorrect password.")
        }

        // MARK: - Ensure persisted identity exists

        guard let userId = user.id else { // Persisted user identity must exist before any session or verification work can continue.
            throw Abort(.internalServerError, reason: "User record missing id.") // Internal error reflects corrupt or incomplete persisted state.
        }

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

            try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user", targetID: userId.uuidString, result: "verification_required", actorUserID: userId, actorType: "user", after: ["verification_options": availableVerificationTypes.joined(separator: ",")], metadata: ["verification_options": availableVerificationTypes.joined(separator: ",")]), on: req)

            return LoginResponseDTO(
                userId: userId, // Client needs the user ID so the next step can start verification for the selected channel.
                token: nil, // No session token is issued until verification completes.
                expiresAt: nil, // No authenticated session exists yet, so there is no session expiry to return.
                verificationRequired: true, // Login is blocked on verification.
                verificationType: nil, // No single channel is chosen yet because the user must choose first.
                verificationExpiresAt: nil,
                verificationResendAvailableAt: nil,
                availableVerificationTypes: availableVerificationTypes // Provide the full set of currently available verification methods.
            )
        }

        // MARK: - Exactly one channel available → auto-start verification

        if availableVerificationTypes.count == 1 { // If exactly one channel exists, the user should not be forced to choose.

            let chosenType = availableVerificationTypes[0] // The only available channel becomes the authoritative next verification step.
            let verificationDestination: String

            if chosenType == "email" { // Auto-start email verification when email is the only valid unverified channel.

                guard let email = user.email?.trimmingCharacters(in: .whitespacesAndNewlines), email.isEmpty == false else {
                    throw Abort(.internalServerError, reason: "User email missing.") // Defensive integrity check in case persisted state drifted.
                }

                verificationDestination = email
            } else {
                guard let phone = user.phone?.trimmingCharacters(in: .whitespacesAndNewlines), phone.isEmpty == false else {
                    throw Abort(.internalServerError, reason: "User phone missing.") // Defensive integrity check in case persisted state drifted.
                }

                verificationDestination = phone
            }

            let verificationState = try await VerificationService.generateVerificationCode(
                userID: userId, // Bind the verification code to the authenticated user account.
                destination: verificationDestination, // Deliver the code to the stored destination for the chosen channel.
                type: chosenType, // Explicit channel keeps multi-channel logic deterministic.
                allowCooldownReuse: true, // Reuse the existing active challenge window so valid-credential login does not fail during resend cooldown.
                req: req // Pass request through so verification service can use request-scoped dependencies.
            )

            try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user", targetID: userId.uuidString, result: "verification_required", actorUserID: userId, actorType: "user", after: AuditRedaction.sanitize(["verification_type": chosenType]), metadata: ["verification_type": chosenType]), on: req)

            return LoginResponseDTO(
                userId: userId, // Client needs the user ID for follow-up verification requests.
                token: nil, // No session token is issued until verification succeeds.
                expiresAt: nil, // No authenticated session exists yet, so there is no session expiry to return.
                verificationRequired: true, // Explicit flag keeps client auth-state handling deterministic.
                verificationType: chosenType, // Tell the client exactly which verification screen to show next.
                verificationExpiresAt: verificationState.expiresAt,
                verificationResendAvailableAt: verificationState.resendAvailableAt,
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

        try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user", targetID: userId.uuidString, result: "success", actorUserID: userId, actorType: "user", metadata: ["session_issued": "true"]), on: req)

        return LoginResponseDTO(
            userId: userId, // Provide the user ID for client-side authenticated state.
            token: token, // Provide the issued session token for subsequent authenticated requests.
            expiresAt: expiresAt, // Return the server-authoritative session expiry so the client does not have to guess.
            verificationRequired: false, // Fully verified user can enter the app immediately.
            verificationType: nil, // No verification screen is needed because login is complete.
            verificationExpiresAt: nil,
            verificationResendAvailableAt: nil,
            availableVerificationTypes: nil // Nil because no verification choice is needed.
        )
    }

    // MARK: - Compatibility lookup helper

    /// Runs an identifier lookup against an optional/legacy column and swallows schema-mismatch failures.
    ///
    /// This keeps login resilient for deployments whose `users` table predates newer optional
    /// identifiers (for example `email` / `phone`) while still allowing username login to succeed.
    private static func bestEffortEmailLookup(
        on db: any Database,
        email: String
    ) async throws -> User? {
        do {
            return try await User.query(on: db)
                .filter(\.$email == email)
                .first()
        } catch {
            return nil
        }
    }

    private static func bestEffortUsernameLookup(
        on db: any Database,
        username: String
    ) async throws -> User? {
        do {
            return try await User.query(on: db)
                .filter(\.$username == username)
                .first()
        } catch {
            return nil
        }
    }

    private static func bestEffortPhoneLookup(
        on db: any Database,
        phone: String
    ) async throws -> User? {
        do {
            return try await User.query(on: db)
                .filter(\.$phone == phone)
                .first()
        } catch {
            return nil
        }
    }
}
