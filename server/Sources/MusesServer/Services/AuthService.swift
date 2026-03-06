import Foundation // Needed for Date operations and string trimming that we use to sanitize input and compute expiry windows.
import Fluent // Needed for database queries using Fluent models so we can fetch/update User/Session/VerificationCode.
import Vapor // Needed for Abort errors and HTTP-friendly failure handling in a Vapor server context.

/// Business logic for authentication.
/// Controllers should remain thin and delegate all authentication decisions to this service.
struct AuthService {

    // MARK: - LOGIN

    /// Attempts login using username + password.
    ///
    /// If the user account has not been verified yet,
    /// a verification code will be generated and sent
    /// instead of issuing a session token.
    static func login(request: LoginRequestDTO, db: any Database) async throws -> LoginResponseDTO {

        // MARK: Input sanitization

        let rawUsername = request.username // Capture raw input because network payloads are untrusted and must be sanitized.
        let rawPassword = request.password // Capture raw input so we can trim whitespace and validate emptiness consistently.

        let username = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines) // Trim to prevent invisible characters causing auth mismatches.
        let password = rawPassword.trimmingCharacters(in: .whitespacesAndNewlines) // Trim so copy/paste whitespace cannot break valid passwords.

        guard username.isEmpty == false else { // Block empty usernames to avoid useless DB queries and ambiguous error handling.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Use a generic message to reduce user enumeration risk.
        }

        guard password.isEmpty == false else { // Block empty passwords early so we don't waste CPU verifying hashes.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Keep errors uniform to reduce info leakage.
        }

        let normalizedUsername = username.lowercased() // Normalize to enforce lowercase-username policy and stable lookups.

        // MARK: Fetch user

        guard let user = try await User.query(on: db) // Query User model via Fluent to fetch stored credentials and verification flags.
            .filter(\.$username == normalizedUsername) // Filter by normalized username to ensure consistent matching.
            .first() else { // If user not found we still return a generic unauthorized response.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic unauthorized avoids revealing whether username exists.
        }

        // MARK: Verify password

        let passwordMatches = try PasswordHasher.verify( // Verify plaintext password against stored hash using your centralized hasher utility.
            plaintext: password, // Provide sanitized plaintext so verify behavior is stable across whitespace issues.
            hash: user.passwordHash // Use stored hash from DB user record.
        )

        guard passwordMatches else { // If password does not match, stop here.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic unauthorized avoids credential enumeration.
        }

        // MARK: Ensure user id exists

        guard let userId = user.id else { // Ensure DB record has an ID since Fluent models can be transient without IDs.
            throw Abort(.internalServerError, reason: "User record missing id.") // This is a server integrity error, not a client error.
        }

        // MARK: Check verification status

        if user.emailVerified == false { // If not verified, do not issue a session yet because verification is a security gate.

            guard let email = user.email else { // Ensure email exists because email verification depends on having a destination.
                throw Abort(.internalServerError, reason: "User email missing.") // Without an email, we cannot complete verification flow.
            }

            try await generateVerificationCode( // Generate + store + send an OTP code for email verification.
                userID: userId, // Tie the code to the user so verify can look it up securely.
                destination: email, // Send the code to the destination email address.
                type: "email", // Use a simple string type for now; later this can become an enum.
                db: db // Use the request-scoped database connection.
            )

            return LoginResponseDTO( // Return a response that tells the client to route to the verification screen.
                userId: userId, // Client needs userId to submit verification attempts.
                token: nil, // No token issued until verification is completed.
                verificationRequired: true // Explicit flag drives the client routing logic.
            )
        }

        // MARK: Create session

        let token = try TokenGenerator.makeSessionToken() // Create a random session token suitable for authenticating future requests.
        let expiresAt = TokenGenerator.defaultExpiry() // Use centralized expiry policy so it is consistent across all session issuance.

        let session = Session( // Build a session model instance that will be persisted to the DB.
            userID: userId, // Tie the session to the user so we can resolve auth context later.
            token: token, // Store token so middleware can validate incoming requests.
            expiresAt: expiresAt // Store expiry so we can reject expired sessions server-side.
        )

        try await session.save(on: db) // Persist the session record before returning token so the client token is immediately valid.

        return LoginResponseDTO( // Return successful login response.
            userId: userId, // Client needs userId as part of session context.
            token: token, // Provide the session token for the client to store and send on future requests.
            verificationRequired: false // Verified user can proceed into the app normally.
        )
    }

    // MARK: - GENERATE VERIFICATION CODE

    /// Generates a verification code and stores it in the database, enforcing resend cooldown and basic anti-spam behavior.
    static func generateVerificationCode(
        userID: UUID,
        destination: String,
        type: String,
        db: any Database
    ) async throws {

        let sanitizedDestination = destination.trimmingCharacters(in: .whitespacesAndNewlines) // Trim destination to avoid whitespace breaking SMTP delivery.

        // Prevent resend spam by checking cooldown

        if let existing = try await VerificationCode.query(on: db) // Query most recent verification code for this user/type.
            .filter(\.$user.$id == userID) // Scope codes to this user.
            .filter(\.$type == type) // Scope codes to this channel type (email/phone/etc).
            .sort(\.$createdAt, .descending) // Ensure newest record is evaluated for cooldown.
            .first() {

            if existing.resendAfter > Date() { // If cooldown not yet elapsed, deny the request.
                throw Abort(.tooManyRequests, reason: "Verification cooldown active.") // This blocks rapid resend spam.
            }
        }

        // Cleanup older unverified codes so only the latest code is valid and the table does not grow unbounded.

        let oldUnverified = try await VerificationCode.query(on: db) // Query all unverified codes for this user/type.
            .filter(\.$user.$id == userID) // Ensure we only touch this user's codes.
            .filter(\.$type == type) // Ensure we only touch this code channel.
            .filter(\.$verified == false) // Only remove unverified codes so history of verified codes can remain if you want auditing.
            .all() // Fetch all matches so we can delete them before creating a new one.

        for code in oldUnverified { // Iterate old codes to remove replay confusion (only newest code should be usable).
            try await code.delete(on: db) // Delete old code record to prevent multiple valid codes existing at once.
        }

        // Generate random 6 digit code

        let rawCode = String(Int.random(in: 100000...999999)) // Generate a 6-digit numeric code; keep it simple for user entry.

        // Hash code before storing

        let codeHash = try Bcrypt.hash(rawCode) // Hash OTP so DB leaks do not reveal usable codes.

        let expiresAt = Date().addingTimeInterval(600) // Set expiry to 10 minutes to limit exposure window.
        let resendAfter = Date().addingTimeInterval(30) // Set resend cooldown to 30 seconds to reduce spam and provider throttling.

        let verification = VerificationCode( // Build DB record for this verification attempt.
            userID: userID, // Associate code with user for later lookup during verification.
            codeHash: codeHash, // Store only the hash, never the raw code.
            type: type, // Store channel identifier for email/phone separation.
            expiresAt: expiresAt, // Store expiry time to enforce TTL.
            resendAfter: resendAfter // Store resend cooldown to enforce pacing.
        )

        try await verification.save(on: db) // Persist the verification record before sending email so we have an authoritative record.

        // Send verification message

        try await EmailService.sendVerificationCode( // Delegate sending to EmailService so transport can be swapped later.
            to: sanitizedDestination, // Use sanitized email to prevent whitespace delivery issues.
            code: rawCode // Send the raw code to the user.
        )
    }

    // MARK: - RESEND VERIFICATION CODE

    /// Resends a verification code for a user and verification type, enforcing the same cooldown logic.
    static func resendVerificationCode(
        userID: UUID,
        type: String,
        db: any Database
    ) async throws {

        guard let user = try await User.find(userID, on: db) else { // Load user so we can resolve destination email.
            throw Abort(.notFound, reason: "User not found.") // If user does not exist, we cannot resend.
        }

        if type == "email" { // Email resend path uses the stored email address.
            guard let email = user.email else { // Ensure email exists before sending.
                throw Abort(.internalServerError, reason: "User email missing.") // Without an email, resend cannot work.
            }

            try await generateVerificationCode( // Reuse existing generation logic so cooldown and cleanup are consistent.
                userID: userID, // User identity for storing code record.
                destination: email, // Email destination.
                type: type, // Keep type consistent.
                db: db // Use request DB handle.
            )

            return // End after successful resend.
        }

        throw Abort(.badRequest, reason: "Unsupported verification type.") // Block unknown types to avoid undefined behavior.
    }

    // MARK: - VERIFY CODE

    /// Verifies a submitted verification code and issues a session on success.
    static func verifyCode(
        userID: UUID,
        submittedCode: String,
        type: String,
        db: any Database
    ) async throws -> LoginResponseDTO {

        let sanitizedCode = submittedCode.trimmingCharacters(in: .whitespacesAndNewlines) // Trim to prevent whitespace making valid codes fail.

        guard sanitizedCode.count == 6 else { // Enforce basic OTP format to reduce useless bcrypt work and noisy error paths.
            throw Abort(.badRequest, reason: "Invalid verification code format.") // Client formatting error.
        }

        guard let verification = try await VerificationCode.query(on: db) // Query latest unverified verification record for this user/type.
            .filter(\.$user.$id == userID) // Ensure code belongs to this user.
            .filter(\.$type == type) // Ensure we verify against the correct channel type.
            .filter(\.$verified == false) // Only consider unverified codes to prevent replay.
            .sort(\.$createdAt, .descending) // Use newest code if multiple exist (should be only one after cleanup).
            .first()
        else {
            throw Abort(.notFound, reason: "Invalid Verification Code") // If no code exists, user must request one.
        }

        guard verification.expiresAt > Date() else { // Enforce expiry to limit attack window.
            throw Abort(.unauthorized, reason: "Verification code expired.") // Expired code cannot be used.
        }

        if verification.attemptCount >= 5 { // Cap attempts to prevent brute force.
            throw Abort(.tooManyRequests, reason: "Too many verification attempts.") // After limit, user must request new code.
        }

        let matches = try Bcrypt.verify(sanitizedCode, created: verification.codeHash) // Verify OTP against hashed version.

        if matches == false { // If OTP does not match, increment attempt count and deny.

            verification.attemptCount += 1 // Track brute force attempts so we can block after threshold.
            try await verification.save(on: db) // Persist attempt increment so repeated tries accumulate.

            throw Abort(.unauthorized, reason: "Invalid verification code.") // Generic invalid code response.
        }

        verification.verified = true // Mark the code as used/verified so it cannot be replayed successfully.
        try await verification.save(on: db) // Persist verified status.

        guard let user = try await User.find(userID, on: db) else { // Load user to update verification flag and to issue session.
            throw Abort(.notFound, reason: "User not found.") // If user is missing, DB is inconsistent.
        }

        if type == "email" { // Email verification path sets emailVerified.
            user.emailVerified = true // Mark user as verified so future logins can issue sessions without OTP.
            try await user.save(on: db) // Persist verification status change.
        } else { // Unknown types should not proceed.
            throw Abort(.badRequest, reason: "Unsupported verification type.") // Defensive check.
        }

        // Issue session immediately after successful verification to complete the flow in one step.

        let token = try TokenGenerator.makeSessionToken() // Generate session token for authenticated requests.
        let expiresAt = TokenGenerator.defaultExpiry() // Use central expiry policy for consistent session lifetime.

        let session = Session( // Create session record for the verified user.
            userID: userID, // Tie session to this user.
            token: token, // Store token for middleware validation.
            expiresAt: expiresAt // Store expiry for server-side enforcement.
        )

        try await session.save(on: db) // Persist session before returning it to ensure it is immediately valid.

        return LoginResponseDTO( // Return same response type as login for client simplicity.
            userId: userID, // Provide userId for client state.
            token: token, // Provide token so client can store it and enter app.
            verificationRequired: false // Verification is now complete.
        )
    }
}