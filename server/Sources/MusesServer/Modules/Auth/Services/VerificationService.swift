import Foundation // Needed for Date math, UUID handling, and whitespace trimming used in verification input sanitation and expiry/cooldown logic.
import Fluent // Needed for Fluent database queries and persistence of VerificationCode, User, and Session models.
import Vapor // Needed for Request, Abort, Bcrypt, and Vapor request-scoped dependencies like req.db and req.client.

/// Service responsible for all verification-code lifecycle behavior.
///
/// This service owns:
/// - verification code generation
/// - resend cooldown enforcement
/// - verification code confirmation
/// - verification-state updates on the user
/// - session issuance after successful verification
///
/// This split is production-grade because verification is its own reusable concern
/// and can later support:
/// - login verification
/// - signup verification
/// - forgot password
/// - email change confirmation
/// - phone verification
struct VerificationService { // Stateless namespace-style service is appropriate because all dependencies are request-scoped and passed per call.

    // MARK: - GENERATE VERIFICATION CODE

    /// Generates a verification code, stores its hash, enforces cooldown,
    /// deletes older unverified codes, and sends the fresh code through EmailService.
    static func generateVerificationCode( // Static function is fine because this service currently has no stored mutable state.
        userID: UUID, // The user who should own and later verify this code.
        destination: String, // The delivery destination, currently expected to be an email address.
        type: String, // Verification channel type, currently "email", but intentionally left flexible for later channels.
        req: Request // Full Vapor request is passed so the service can use req.db and req.client consistently.
    ) async throws { // Throws on invalid state, cooldown violation, DB failure, hashing failure, or transport failure.

        let db = req.db // Capture the request-scoped database once so all DB operations stay consistent within this request.
        let sanitizedDestination = destination.trimmingCharacters(in: .whitespacesAndNewlines) // Trim invisible surrounding whitespace so stored emails/destinations behave predictably.

        guard sanitizedDestination.isEmpty == false else { // Reject empty destination because sending a verification message without a real destination is invalid server state.
            throw Abort(.internalServerError, reason: "Verification destination missing.") // Internal error is appropriate because this should never happen in a healthy persisted user record.
        }

        // MARK: Enforce resend cooldown

        if let existing = try await VerificationCode.query(on: db) // Query for the newest existing verification code so resend cooldown can be enforced.
            .filter(\.$user.$id == userID) // Restrict query to this specific user so other users' codes never influence behavior.
            .filter(\.$type == type) // Restrict query to this verification channel so email and future phone codes remain independent.
            .sort(\.$createdAt, .descending) // Sort newest first because cooldown must be based on the latest issued code.
            .first() { // Only the most recent matching code is relevant to resend pacing.

            if existing.resendAfter > Date() { // If resendAfter is still in the future, this request is too soon.
                throw Abort(.tooManyRequests, reason: "Verification cooldown active.") // Rate-limit response protects providers and reduces spam abuse.
            }
        }

        // MARK: Delete old unverified codes

        let oldUnverifiedCodes = try await VerificationCode.query(on: db) // Query all old unverified codes so only one active code remains valid at any time.
            .filter(\.$user.$id == userID) // Limit cleanup to this user only so no unrelated records are touched.
            .filter(\.$type == type) // Limit cleanup to this channel only so different verification channels do not collide.
            .filter(\.$verified == false) // Only old unverified codes should be removed because verified history may still be useful.
            .all() // Fetch all matches so they can be deleted before issuing the fresh replacement code.

        for oldCode in oldUnverifiedCodes { // Iterate each stale code so replay ambiguity is eliminated completely.
            try await oldCode.delete(on: db) // Delete stale record so only the newly issued code can succeed.
        }

        // MARK: Generate new code

        let rawCode = try CodeGenerator.makeNumericCode() // Use centralized code generation utility so generation policy is consistent across all verification flows.
        let codeHash = try Bcrypt.hash(rawCode) // Hash the raw code before persistence so database leaks do not expose usable OTP values.

        let expiresAt = CodeGenerator.defaultExpiry() // Use centralized expiry policy so OTP lifetime stays consistent everywhere.
        let resendAfter = Date().addingTimeInterval(30) // Resend cooldown is 30 seconds to prevent spam and provider abuse.

        print("VerificationService: generated code \(rawCode) for \(sanitizedDestination)") // Temporary debug log to confirm code generation and destination resolution.
        
        let verificationCode = VerificationCode( // Build a new verification code record representing this verification attempt.
            userID: userID, // Bind the record to the user so later verification lookup is account-specific.
            codeHash: codeHash, // Persist only the hashed representation so raw code never lands in the database.
            type: type, // Persist the verification channel type to support parallel future verification mechanisms cleanly.
            expiresAt: expiresAt, // Persist expiry timestamp so server validation remains authoritative.
            resendAfter: resendAfter // Persist resend cooldown so abuse resistance survives across requests.
        )

        try await verificationCode.save(on: db) // Save before sending email so the server state remains authoritative even if transport succeeds but response path fails.

        // MARK: Send verification message

        if type == "email" { // Current implementation supports email transport; this branch can later be extended with phone/SMS support.
            let queue = JobQueue(app: req.application) // Create queue wrapper using the current Vapor application so work can continue after request returns.
            print("VerificationService: queueing verification email for \(sanitizedDestination)") // Temporary debug log to confirm job enqueue path is hit.
            queue.enqueue( // Enqueue background job instead of blocking request on provider latency.
                EmailVerificationJob(
                    email: sanitizedDestination,
                    code: rawCode
                )
            )
            return // Exit after successful queue submission so function does not fall through to unsupported type handling.
        }

        throw Abort(.badRequest, reason: "Unsupported verification type.") // Explicitly reject unknown verification types until they are intentionally implemented.
    }

    // MARK: - RESEND VERIFICATION CODE

    /// Resends a verification code by reusing the same generation pipeline.
    static func resendVerificationCode( // Static helper keeps resend behavior centralized and consistent with original issuance behavior.
        userID: UUID, // The user requesting that a new code be delivered.
        type: String, // The verification channel to resend, currently expected to be "email".
        req: Request // Full request gives access to request-scoped DB and client dependencies.
    ) async throws { // Throws on user lookup failure, unsupported type, cooldown failure, or transport failure.

        let db = req.db // Capture request-scoped database handle for user lookup and any downstream verification work.

        guard let user = try await User.find(userID, on: db) else { // Load the user so the service can determine which destination should receive the resend.
            throw Abort(.notFound, reason: "User not found.") // If user does not exist, resend cannot proceed.
        }

        if type == "email" { // Email resend path uses the user's persisted email address as the destination.
            guard let email = user.email else { // Ensure user record actually contains an email before trying to send.
                throw Abort(.internalServerError, reason: "User email missing.") // Missing email indicates inconsistent persisted state.
            }

            try await generateVerificationCode( // Reuse exact generation logic so cleanup, cooldown, hashing, and delivery rules stay identical.
                userID: userID, // Same user is receiving the resend.
                destination: email, // Persisted email is the destination for the resend.
                type: type, // Preserve channel type so correct records are affected.
                req: req // Pass through request so downstream dependencies remain request-scoped.
            )

            return // Stop after successful resend so no unsupported-type error is thrown.
        }

        throw Abort(.badRequest, reason: "Unsupported verification type.") // Explicit defensive branch for any unimplemented verification channel.
    }

    // MARK: - VERIFY CODE

    /// Verifies a submitted code and issues a session on success.
    static func verifyCode( // Static function keeps verification confirmation logic centralized and reusable.
        userID: UUID, // The user whose submitted code should be verified.
        submittedCode: String, // The raw code sent by the client; this must always be treated as untrusted input.
        type: String, // The verification channel being confirmed, currently expected to be "email".
        req: Request // Full request gives the service access to req.db and any future request-scoped services.
    ) async throws -> LoginResponseDTO { // Returns login-style DTO so client auth flow can remain unified after verification completes.

        let db = req.db // Capture request-scoped database handle so all reads/writes occur in the current request context.
        let sanitizedCode = submittedCode.trimmingCharacters(in: .whitespacesAndNewlines) // Trim code input so copy-paste whitespace does not break legitimate submissions.

        guard sanitizedCode.count == 6 else { // Enforce expected OTP length before bcrypt work because bcrypt is intentionally expensive.
            throw Abort(.badRequest, reason: "Invalid verification code format.") // Reject malformed submissions early as client-side input issues.
        }

        guard let verification = try await VerificationCode.query(on: db) // Query newest unverified code for this user and channel.
            .filter(\.$user.$id == userID) // Restrict verification lookup to the intended user.
            .filter(\.$type == type) // Restrict verification lookup to the intended verification channel.
            .filter(\.$verified == false)
            .filter(\.$expiresAt > Date()) // Only active unverified codes should be eligible.
            .sort(\.$createdAt, .descending) // Newest first so most recent issuance is authoritative.
            .first()
        else {
            throw Abort(.notFound, reason: "Invalid verification code.") // If no active code exists, user must request a fresh one.
        }

        if verification.attemptCount >= 5 { // Enforce brute-force threshold to prevent unlimited guessing.
            throw Abort(.tooManyRequests, reason: "Too many verification attempts.") // User must request a new code after too many failures.
        }

        let matches = try Bcrypt.verify(sanitizedCode, created: verification.codeHash) // Compare submitted raw code against stored hashed value securely.

        if matches == false { // Handle invalid code path explicitly so failed attempts are durably tracked.

            verification.attemptCount += 1 // Increment attempt count to harden endpoint against brute-force abuse.
            try await verification.save(on: db) // Persist increment immediately so repeated bad submissions accumulate across requests.

            throw Abort(.unauthorized, reason: "Invalid verification code.") // Return generic invalid-code error after state was safely updated.
        }

        verification.verified = true // Mark the code as consumed so it cannot be replayed successfully later.
        try await verification.save(on: db) // Persist consumed state before modifying user verification flags or issuing a session.

        guard let user = try await User.find(userID, on: db) else { // Load user record so verification state can be updated before session issuance.
            throw Abort(.notFound, reason: "User not found.") // Missing user here indicates inconsistent DB state relative to verification record.
        }

        if type == "email" { // Email verification should toggle the user's emailVerified flag.
            user.emailVerified = true // Mark account as email-verified so future logins bypass verification challenge.
            try await user.save(on: db) // Persist verification-state change so it survives future requests and server restarts.
        } else { // Reject unknown channel types until deliberately implemented.
            throw Abort(.badRequest, reason: "Unsupported verification type.") // Defensive rejection prevents undefined state transitions.
        }

        let token = try TokenGenerator.makeSessionToken() // Generate fresh authenticated session token because verification completion finalizes login.
        let expiresAt = TokenGenerator.defaultExpiry() // Apply centralized session-expiry policy so verification-based sessions behave like normal sessions.

        let session = Session( // Build session model representing newly authenticated user session.
            userID: userID, // Associate session with the verified user.
            token: token, // Persist issued session token so future auth middleware can resolve it.
            expiresAt: expiresAt // Persist expiry so server-side auth remains authoritative.
        )

        try await session.save(on: db) // Save session before returning so client can use token immediately without race conditions.

        return LoginResponseDTO( // Return the same response shape used by login so client auth pipeline stays simple.
            userId: userID, // Client needs user ID for authenticated state.
            token: token, // Client needs token to make future authenticated requests.
            verificationRequired: false // Verification is complete, so client can enter the main application.
        )
    }
}

