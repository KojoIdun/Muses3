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

        // MARK: - Verification policy enforcement

        let unverifiedVerificationTypes = pendingVerificationTypes(for: user) // Pending identifier verification (signup completion) always takes priority over periodic step-up verification.
        if unverifiedVerificationTypes.isEmpty == false {
            return try await startVerificationFlow(
                user: user,
                userID: userId,
                verificationTypes: unverifiedVerificationTypes,
                reason: "identifier_not_verified",
                req: req
            )
        }

        let periodicVerificationTypes = reachableVerificationTypes(for: user) // Fully verified users can still be step-up challenged using any reachable verified channel.
        if periodicVerificationTypes.isEmpty == false {
            let verificationRecencyWindow: TimeInterval = 60 * 60 * 24 // Require fresh verification at least once every 24 hours.
            let hasFreshVerification = try await hasRecentVerificationCompletion(
                userID: userId,
                now: Date(),
                recencyWindow: verificationRecencyWindow,
                on: db
            )

            if hasFreshVerification == false {
                return try await startVerificationFlow(
                    user: user,
                    userID: userId,
                    verificationTypes: periodicVerificationTypes,
                    reason: "periodic_reverification_required",
                    req: req
                )
            }

            // Option B: explicit logout always invalidates the grace period.
            // Even if the user verified within the last 24 hours, if they
            // explicitly logged out after that verification we require them
            // to reverify before issuing a new session.
            let wasExplicitlyLoggedOut = try await hasExplicitLogoutAfterLastVerification(
                userID: userId,
                on: db
            )
            if wasExplicitlyLoggedOut {
                return try await startVerificationFlow(
                    user: user,
                    userID: userId,
                    verificationTypes: periodicVerificationTypes,
                    reason: "explicit_logout_reverification_required",
                    req: req
                )
            }
        }

        // MARK: - No verification needed → create session

        let issued = try await SessionSecurityService.issueAuthSessionBundle(userID: userId, req: req)

        try await req.application.auditService.record(AuditDescriptor(action: "auth.login", targetType: "user", targetID: userId.uuidString, result: "success", actorUserID: userId, actorType: "user", metadata: ["session_issued": "true"]), on: req)

        return LoginResponseDTO(
            userId: userId, // Provide the user ID for client-side authenticated state.
            accessToken: issued.accessToken,
            accessTokenExpiresAt: issued.accessTokenExpiresAt,
            refreshToken: issued.refreshToken,
            refreshTokenExpiresAt: issued.refreshTokenExpiresAt,
            verificationRequired: false, // Fully verified user can enter the app immediately.
            verificationType: nil, // No verification screen is needed because login is complete.
            verificationExpiresAt: nil,
            verificationResendAvailableAt: nil,
            availableVerificationTypes: nil // Nil because no verification choice is needed.
        )
    }

    // MARK: - Compatibility lookup helper

    private static func pendingVerificationTypes(for user: User) -> [String] {
        var types: [String] = []
        if let email = user.email, email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false, user.emailVerified == false {
            types.append("email")
        }
        if let phone = user.phone, phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false, user.phoneVerified == false {
            types.append("phone")
        }
        return types
    }

    private static func reachableVerificationTypes(for user: User) -> [String] {
        var types: [String] = []
        if let email = user.email, email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
            types.append("email")
        }
        if let phone = user.phone, phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
            types.append("phone")
        }
        return types
    }

    private static func startVerificationFlow(
        user: User,
        userID: UUID,
        verificationTypes: [String],
        reason: String,
        req: Request
    ) async throws -> LoginResponseDTO {
        if verificationTypes.count > 1 {
            try await req.application.auditService.record(
                AuditDescriptor(
                    action: "auth.login",
                    targetType: "user",
                    targetID: userID.uuidString,
                    result: "verification_required",
                    actorUserID: userID,
                    actorType: "user",
                    after: ["verification_options": verificationTypes.joined(separator: ",")],
                    metadata: ["verification_options": verificationTypes.joined(separator: ","), "reason": reason]
                ),
                on: req
            )

            return LoginResponseDTO(
                userId: userID,
                verificationRequired: true,
                verificationType: nil,
                verificationExpiresAt: nil,
                verificationResendAvailableAt: nil,
                availableVerificationTypes: verificationTypes
            )
        }

        let chosenType = verificationTypes[0]
        let verificationDestination: String
        if chosenType == "email" {
            guard let email = user.email?.trimmingCharacters(in: .whitespacesAndNewlines), email.isEmpty == false else {
                throw Abort(.internalServerError, reason: "User email missing.")
            }
            verificationDestination = email
        } else {
            guard let phone = user.phone?.trimmingCharacters(in: .whitespacesAndNewlines), phone.isEmpty == false else {
                throw Abort(.internalServerError, reason: "User phone missing.")
            }
            verificationDestination = phone
        }

        let verificationState = try await VerificationService.generateVerificationCode(
            userID: userID,
            destination: verificationDestination,
            type: chosenType,
            allowCooldownReuse: true,
            req: req
        )

        try await req.application.auditService.record(
            AuditDescriptor(
                action: "auth.login",
                targetType: "user",
                targetID: userID.uuidString,
                result: "verification_required",
                actorUserID: userID,
                actorType: "user",
                after: AuditRedaction.sanitize(["verification_type": chosenType]),
                metadata: ["verification_type": chosenType, "reason": reason]
            ),
            on: req
        )

        return LoginResponseDTO(
            userId: userID,
            verificationRequired: true,
            verificationType: chosenType,
            verificationExpiresAt: verificationState.expiresAt,
            verificationResendAvailableAt: verificationState.resendAvailableAt,
            availableVerificationTypes: nil
        )
    }

    private static func hasRecentVerificationCompletion(
        userID: UUID,
        now: Date,
        recencyWindow: TimeInterval,
        on db: any Database
    ) async throws -> Bool {
        let latestEmailVerification = try await VerificationCode.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$type == "email")
            .filter(\.$verified == true)
            .sort(\.$createdAt, .descending)
            .first()

        let latestPhoneVerification = try await VerificationCode.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$type == "phone")
            .filter(\.$verified == true)
            .sort(\.$createdAt, .descending)
            .first()

        let latestVerifiedAt = [latestEmailVerification?.createdAt, latestPhoneVerification?.createdAt]
            .compactMap { $0 }
            .max()

        guard let latestVerifiedAt else {
            return false
        }

        return latestVerifiedAt >= now.addingTimeInterval(-recencyWindow)
    }

    /// Returns true when the user's most recent explicit logout happened after their most recent
    /// successful verification — meaning the grace period has been "cancelled" by the logout.
    ///
    /// Logic:
    /// - Find the most recent session revoked with reason "user_requested_logout".
    /// - Find the most recent verified code (email or phone).
    /// - If the logout timestamp is newer than the verification timestamp (or no verification exists),
    ///   the user must reverify before receiving a new session.
    ///
    /// Once the user completes verification after logging out, a fresh verification code is recorded
    /// and the next call will return false, restoring normal 24-hour grace behaviour.
    private static func hasExplicitLogoutAfterLastVerification(
        userID: UUID,
        on db: any Database
    ) async throws -> Bool {
        let mostRecentLogoutSession = try await Session.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$revokedReason == "user_requested_logout")
            .sort(\.$revokedAt, .descending)
            .first()

        guard let mostRecentLogoutSession, let logoutAt = mostRecentLogoutSession.revokedAt else {
            return false // No explicit logout on record — grace period stands.
        }

        let latestEmailVerification = try await VerificationCode.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$type == "email")
            .filter(\.$verified == true)
            .sort(\.$createdAt, .descending)
            .first()

        let latestPhoneVerification = try await VerificationCode.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$type == "phone")
            .filter(\.$verified == true)
            .sort(\.$createdAt, .descending)
            .first()

        let latestVerifiedAt = [latestEmailVerification?.createdAt, latestPhoneVerification?.createdAt]
            .compactMap { $0 }
            .max()

        guard let latestVerifiedAt else {
            return true // Logout exists but no verification record at all — require reverification.
        }

        return logoutAt > latestVerifiedAt // Logout happened after last verification → require reverification.
    }

    /// Runs an identifier lookup against an optional/legacy column.
    ///
    /// Swallows only schema-mismatch errors (column does not exist yet in older
    /// deployments). All other errors — transient DB failures, connection timeouts,
    /// pool exhaustion — are re-thrown so the caller surfaces them correctly instead
    /// of collapsing them into a misleading "account not found" response.
    private static func bestEffortEmailLookup(
        on db: any Database,
        email: String
    ) async throws -> User? {
        do {
            return try await User.query(on: db)
                .filter(\.$email == email)
                .first()
        } catch {
            guard isSchemaCompatibilityError(error) else { throw error }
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
            guard isSchemaCompatibilityError(error) else { throw error }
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
            guard isSchemaCompatibilityError(error) else { throw error }
            return nil
        }
    }

    /// Returns true when the error is a schema-mismatch (column/table absent in an older
    /// deployment). These are the ONLY errors that should be silenced by bestEffort lookups.
    /// Transient DB errors must propagate — silencing them produces "account not found"
    /// responses during outages, causing user confusion and masking real incidents.
    private static func isSchemaCompatibilityError(_ error: any Error) -> Bool {
        let description = String(describing: error).lowercased()
        return description.contains("column") && (
            description.contains("does not exist") ||
            description.contains("undefined") ||
            description.contains("no such")
        )
    }
}
