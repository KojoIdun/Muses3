import Foundation // Needed for Date math, UUID handling, and whitespace trimming used in verification input sanitation and expiry/cooldown logic.
import Fluent // Needed for Fluent database queries and persistence of VerificationCode, User, Session, and SignupVerificationChallenge models.
import Vapor // Needed for Request, Abort, Bcrypt, and Vapor request-scoped dependencies like req.db and req.client.

/// Service responsible for all verification-code lifecycle behavior.
///
/// This service owns:
/// - verification code generation
/// - resend cooldown enforcement
/// - verification code confirmation
/// - verification-state updates on the user
/// - session issuance after successful verification
/// - signup draft verification
/// - signup draft resend behavior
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
    /// deletes older unverified codes, and sends the fresh code through the correct channel service.
    static func generateVerificationCode( // Static function is fine because this service currently has no stored mutable state.
        userID: UUID, // The user who should own and later verify this code.
        destination: String, // The delivery destination, currently email or phone.
        type: String, // Verification channel type, expected for now to be "email" or "phone".
        allowCooldownReuse: Bool = false, // When true, an active cooldown returns the existing authoritative timing instead of failing the caller.
        req: Request // Full Vapor request is passed so the service can use req.db and req.client consistently.
    ) async throws -> VerificationResendResponseDTO { // Returns authoritative OTP timing so clients can stay aligned with server cooldown/expiry state.

        let db = req.db // Capture the request-scoped database once so all DB operations stay consistent within this request.
        let sanitizedDestination = destination.trimmingCharacters(in: .whitespacesAndNewlines) // Trim invisible surrounding whitespace so stored destinations behave predictably.
        let normalizedType = try VerificationPolicyService.requireSupportedVerificationType(type) // Normalize and validate the verification channel once so all downstream logic uses one canonical value.
        guard sanitizedDestination.isEmpty == false else { // Reject empty destinations because sending a verification message without a real destination is invalid server state.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.request", targetType: "user", targetID: userID.uuidString, result: "failure", actorUserID: userID, actorType: "user", reasonCode: "missing_destination", metadata: ["channel": normalizedType]), on: req)
            throw Abort(.internalServerError, reason: "Verification destination missing.") // Internal error is appropriate because this should never happen in a healthy persisted user record.
        }

        // MARK: Enforce resend cooldown

        if let existing = try await VerificationCode.query(on: db) // Query for the newest existing verification code so resend cooldown can be enforced.
            .filter(\.$user.$id == userID) // Restrict the query to this specific user so other users' codes never influence behavior.
            .filter(\.$type == normalizedType) // Restrict the query to this verification channel so email and phone codes remain independent.
            .sort(\.$createdAt, .descending) // Sort newest first because cooldown must be based on the latest issued code.
            .first() { // Only the most recent matching code is relevant to resend pacing.

            if existing.resendAfter > Date() { // If resendAfter is still in the future, this request is too soon.
                if allowCooldownReuse { // Login should not fail for valid credentials simply because a prior verification challenge is still cooling down.
                    try await req.application.auditService.record(
                        AuditDescriptor(
                            action: "auth.verification.request",
                            targetType: "user",
                            targetID: userID.uuidString,
                            result: "success",
                            actorUserID: userID,
                            actorType: "user",
                            reasonCode: "cooldown_reused",
                            metadata: ["channel": normalizedType]
                        ),
                        on: req
                    )
                    return VerificationResendResponseDTO(
                        channel: normalizedType,
                        expiresAt: existing.expiresAt,
                        resendAvailableAt: existing.resendAfter
                    )
                }
                try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.request", targetType: "user", targetID: userID.uuidString, result: "failure", actorUserID: userID, actorType: "user", reasonCode: "cooldown_active", metadata: ["channel": normalizedType]), on: req)
                throw Abort(.tooManyRequests, reason: "Verification cooldown active.") // Rate-limit response protects providers and reduces spam abuse.
            }
        }

        // MARK: Delete old unverified codes

        let oldUnverifiedCodes = try await VerificationCode.query(on: db) // Query all old unverified codes so only one active code remains valid at any time.
            .filter(\.$user.$id == userID) // Limit cleanup to this user only so no unrelated records are touched.
            .filter(\.$type == normalizedType) // Limit cleanup to this channel only so different verification channels do not collide.
            .filter(\.$verified == false) // Only old unverified codes should be removed because verified history may still be useful later.
            .all() // Fetch all matches so they can be deleted before issuing the fresh replacement code.

        for oldCode in oldUnverifiedCodes { // Iterate each stale code so replay ambiguity is eliminated completely.
            try await oldCode.delete(on: db) // Delete the stale record so only the newly issued code can succeed.
        }

        // MARK: Generate new code

        let rawCode = try CodeGenerator.makeNumericCode() // Generate the fresh numeric OTP using centralized policy.
        let codeHash = try Bcrypt.hash(rawCode) // Hash before persistence so database leaks do not expose usable OTPs.
        let expiresAt = CodeGenerator.defaultExpiry() // Use centralized OTP expiry policy so verification behavior stays consistent.
        let resendAfter = Date().addingTimeInterval(VerificationPolicyService.resendCooldown) // Set resend cooldown boundary so provider traffic and abuse remain controlled.

        let verificationCode = VerificationCode( // Build a normal user verification-code record for the existing login verification flow.
            userID: userID, // Bind the record to the authenticated user being challenged.
            codeHash: codeHash, // Persist only the hashed code so plaintext OTP never lands in the database.
            type: normalizedType, // Persist the channel type as the current normal verification flow expects.
            expiresAt: expiresAt, // Persist authoritative OTP expiry for this verification attempt.
            resendAfter: resendAfter // Persist authoritative resend cooldown for this verification attempt.
        )

        try await verificationCode.save(on: db) // Save before sending the message so the server state remains authoritative even if transport succeeds but response handling fails.
        try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.request", targetType: "user", targetID: userID.uuidString, result: "success", actorUserID: userID, actorType: "user", metadata: AuditRedaction.sanitize(["channel": normalizedType, "destination": sanitizedDestination])), on: req)

        // MARK: Send verification message

        if normalizedType == VerificationPolicyService.emailType { // Email transport is handled here so the verification primitive can remain channel-aware but not channel-duplicated.

            let queue = JobQueue(app: req.application) // Create queue wrapper using the current Vapor application so work can continue after the request returns.
            queue.enqueue( // Enqueue the email job instead of blocking the request on provider latency.
                EmailVerificationJob( // Reuse the existing email job because email delivery is already asynchronous in your current architecture.
                    email: sanitizedDestination, // Use the sanitized destination so outbound transport is deterministic.
                    code: rawCode // Pass the raw code only to the delivery layer because only the recipient should receive it in plaintext.
                )
            )

            return VerificationResendResponseDTO(
                channel: normalizedType,
                expiresAt: expiresAt,
                resendAvailableAt: resendAfter
            ) // Return authoritative timing after successful queue submission so the client can mirror server cooldown state.
        }

        if normalizedType == VerificationPolicyService.phoneType { // Phone transport is handled here so the same verification service can support SMS without duplicating verification logic.

            let smsService = SMSService(client: req.client) // Build the SMS service using the request-scoped client so outbound transport remains injectable and testable.
            try await smsService.sendVerificationCode( // Send the code through the SMS service for phone verification.
                to: sanitizedDestination, // Use the sanitized phone destination so provider calls are made with normalized data.
                code: rawCode // Pass the raw verification code only to the delivery layer because only the user should receive it in plaintext.
            )

            return VerificationResendResponseDTO(
                channel: normalizedType,
                expiresAt: expiresAt,
                resendAvailableAt: resendAfter
            ) // Return authoritative timing after successful SMS submission so the client can mirror server cooldown state.
        }

        throw Abort(.internalServerError, reason: "Unsupported verification type.") // Defensive fallback keeps return behavior explicit if policy support drifts unexpectedly.
    }

    // MARK: - RESEND VERIFICATION CODE

    /// Resends a verification code by reusing the same generation pipeline.
    static func resendVerificationCode( // Static helper keeps resend behavior centralized and consistent with original issuance behavior.
        userID: UUID, // The user requesting that a new code be delivered.
        type: String, // The verification channel to resend, currently expected to be "email" or "phone".
        req: Request // Full request gives access to request-scoped DB and client dependencies.
    ) async throws -> VerificationResendResponseDTO { // Returns server-authored timing so clients can render cooldown/expiry accurately.

        let db = req.db // Capture the request-scoped database handle for user lookup and any downstream verification work.
        let normalizedType = try VerificationPolicyService.requireSupportedVerificationType(type) // Normalize and validate the verification channel once so all downstream logic uses one canonical value.
        guard let user = try await User.find(userID, on: db) else { // Load the user so the service can determine which destination should receive the resend.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.resend", targetType: "user", targetID: userID.uuidString, result: "failure", actorUserID: userID, actorType: "user", reasonCode: "user_not_found"), on: req)
            throw Abort(.notFound, reason: "User not found.") // If the user does not exist, resend cannot proceed.
        }

        if normalizedType == VerificationPolicyService.emailType { // Email resend path uses the user's persisted email address as the destination.

            guard let email = user.email else { // Ensure the user record actually contains an email before trying to send.
                throw Abort(.internalServerError, reason: "User email missing.") // Missing email indicates inconsistent persisted state.
            }

            let resendState = try await generateVerificationCode( // Reuse exact generation logic so cleanup, cooldown, hashing, and delivery rules stay identical.
                userID: userID, // Same user is receiving the resend.
                destination: email, // Persisted email is the destination for the resend.
                type: VerificationPolicyService.emailType, // Preserve explicit channel type so the correct records are affected.
                req: req // Pass through the request so downstream dependencies remain request-scoped.
            )
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.resend", targetType: "user", targetID: userID.uuidString, result: "success", actorUserID: userID, actorType: "user", metadata: ["channel": VerificationPolicyService.emailType]), on: req)

            return resendState // Stop after successful resend so no unsupported-type error is thrown.
        }

        if normalizedType == VerificationPolicyService.phoneType { // Phone resend path uses the user's persisted phone number as the destination.

            guard let phone = user.phone else { // Ensure the user record actually contains a phone number before trying to send.
                throw Abort(.internalServerError, reason: "User phone missing.") // Missing phone indicates inconsistent persisted state.
            }

            let resendState = try await generateVerificationCode( // Reuse exact generation logic so cleanup, cooldown, hashing, and delivery rules stay identical.
                userID: userID, // Same user is receiving the resend.
                destination: phone, // Persisted phone is the destination for the resend.
                type: VerificationPolicyService.phoneType, // Preserve explicit channel type so the correct records are affected.
                req: req // Pass through the request so downstream dependencies remain request-scoped.
            )
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.resend", targetType: "user", targetID: userID.uuidString, result: "success", actorUserID: userID, actorType: "user", metadata: ["channel": VerificationPolicyService.phoneType]), on: req)

            return resendState // Stop after successful resend so no unsupported-type error is thrown.
        }

        throw Abort(.badRequest, reason: "Unsupported verification type.") // Defensive fallback for compiler exhaustiveness; normalizedType should already be validated.
    }

    // MARK: - VERIFY CODE

    /// Verifies a submitted code and issues a session on success.
    static func verifyCode( // Static function keeps verification confirmation logic centralized and reusable.
        userID: UUID, // The user whose submitted code should be verified.
        submittedCode: String, // The raw code sent by the client; this must always be treated as untrusted input.
        type: String, // The verification channel being confirmed, currently expected to be "email" or "phone".
        req: Request // Full request gives the service access to req.db and any future request-scoped services.
    ) async throws -> LoginResponseDTO { // Returns login-style DTO so the client auth flow can remain unified after verification completes.

        let db = req.db // Capture the request-scoped database handle so all reads/writes occur in the current request context.
        let sanitizedCode = submittedCode.trimmingCharacters(in: .whitespacesAndNewlines) // Trim code input so copy-paste whitespace does not break legitimate submissions.
        let normalizedType = try VerificationPolicyService.requireSupportedVerificationType(type) // Normalize and validate the verification channel once so all downstream logic uses one canonical value.
        guard sanitizedCode.count == AuthPolicy.Verification.codeLength else { // Enforce expected OTP length before bcrypt work because bcrypt is intentionally expensive.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.complete", targetType: "user", targetID: userID.uuidString, result: "failure", actorUserID: userID, actorType: "user", reasonCode: "invalid_code_format", metadata: ["channel": normalizedType]), on: req)
            throw Abort(.badRequest, reason: "Invalid verification code format.") // Reject malformed submissions early as client-side input issues.
        }

        guard let verification = try await VerificationCode.query(on: db) // Query the newest active unverified code for this user and channel.
            .filter(\.$user.$id == userID) // Restrict verification lookup to the intended user.
            .filter(\.$type == normalizedType) // Restrict verification lookup to the intended verification channel.
            .filter(\.$verified == false) // Only unused codes should be eligible.
            .filter(\.$expiresAt > Date()) // Only active non-expired codes should be eligible.
            .sort(\.$createdAt, .descending) // Newest first so the most recent issuance is authoritative.
            .first() // Fetch the single current authoritative code.
        else {
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.complete", targetType: "user", targetID: userID.uuidString, result: "failure", actorUserID: userID, actorType: "user", reasonCode: "active_code_missing", metadata: ["channel": normalizedType]), on: req)
            throw Abort(.notFound, reason: "Invalid verification code.") // If no active code exists, the user must request a fresh one.
        }

        if verification.attemptCount >= VerificationPolicyService.maxAttempts { // Enforce brute-force threshold to prevent unlimited guessing.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.complete", targetType: "user", targetID: userID.uuidString, result: "failure", actorUserID: userID, actorType: "user", reasonCode: "max_attempts_exceeded", metadata: ["channel": normalizedType]), on: req)
            throw Abort(.tooManyRequests, reason: "Too many verification attempts.") // The user must request a new code after too many failures.
        }

        let matches = try Bcrypt.verify(sanitizedCode, created: verification.codeHash) // Compare the submitted raw code against the stored hash securely.

        if matches == false { // Handle invalid code path explicitly so failed attempts are durably tracked.

            verification.attemptCount += 1 // Increment attempt count to harden the endpoint against brute-force abuse.
            try await verification.save(on: db) // Persist the increment immediately so repeated bad submissions accumulate across requests.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.complete", targetType: "user", targetID: userID.uuidString, result: "failure", actorUserID: userID, actorType: "user", reasonCode: "invalid_code", metadata: ["channel": normalizedType]), on: req)

            throw Abort(.unauthorized, reason: "Invalid verification code.") // Return generic invalid-code error after state was safely updated.
        }

        verification.verified = true // Mark the code as consumed so it cannot be replayed successfully later.
        try await verification.save(on: db) // Persist the consumed state before modifying user verification flags or issuing a session.

        guard let user = try await User.find(userID, on: db) else { // Load the user record so verification state can be updated before session issuance.
            throw Abort(.notFound, reason: "User not found.") // Missing user here indicates inconsistent DB state relative to the verification record.
        }

        if normalizedType == VerificationPolicyService.emailType { // Email verification should toggle the user's emailVerified flag.
            user.emailVerified = true // Mark the account as email-verified so future logins can bypass the email verification challenge.
            try await user.save(on: db) // Persist the verification-state change so it survives future requests and server restarts.
        } else if normalizedType == VerificationPolicyService.phoneType { // Phone verification should toggle the user's phoneVerified flag.
            user.phoneVerified = true // Mark the account as phone-verified so future logins can bypass the phone verification challenge.
            try await user.save(on: db) // Persist the verification-state change so it survives future requests and server restarts.
        } 

        let token = try TokenGenerator.makeSessionToken() // Generate a fresh authenticated session token because verification completion finalizes login.
        let expiresAt = TokenGenerator.defaultExpiry() // Apply centralized session-expiry policy so verification-based sessions behave like normal sessions.

        let session = Session( // Build the session model representing the newly authenticated user session.
            userID: userID, // Associate the session with the verified user.
            token: token, // Persist the issued session token so future auth middleware can resolve it.
            expiresAt: expiresAt // Persist expiry so server-side auth remains authoritative.
        )

        try await session.save(on: db) // Save the session before returning so the client can use the token immediately without race conditions.

        try await req.application.auditService.record(AuditDescriptor(action: "auth.verification.complete", targetType: "user", targetID: userID.uuidString, result: "success", actorUserID: userID, actorType: "user", before: normalizedType == VerificationPolicyService.emailType ? ["email_verified": "false"] : ["phone_verified": "false"], after: normalizedType == VerificationPolicyService.emailType ? ["email_verified": "true"] : ["phone_verified": "true"], metadata: ["channel": normalizedType, "session_issued": "true"]), on: req)

        return LoginResponseDTO( // Return the same response shape used by login so the client auth pipeline stays simple.
            userId: userID, // The client needs the user ID for authenticated state.
            token: token, // The client needs the token to make future authenticated requests.
            expiresAt: expiresAt, // Return the server-authoritative session expiry so the client runtime can mirror server lifetime exactly.
            verificationRequired: false, // Verification is complete, so the client can enter the main application.
            verificationType: nil, // No verification screen is needed anymore because verification has completed.
            verificationExpiresAt: nil, // There is no active pending challenge after successful verification completion.
            verificationResendAvailableAt: nil, // Resend timing is irrelevant once verification has fully completed.
            availableVerificationTypes: nil // No verification options are needed anymore because verification has completed.
        )
    }

    // MARK: - Signup Draft Verification

    /// Verifies a signup draft identifier code in a transaction so challenge and draft state cannot drift apart.
    ///
    /// Flow:
    /// - sanitize boundary input
    /// - load draft
    /// - ensure draft is still awaiting identifier verification
    /// - load the newest matching unverified challenge
    /// - enforce expiry and attempt ceiling
    /// - increment attempts on failure
    /// - mark challenge verified on success
    /// - mark the correct draft identifier as verified
    /// - advance draft state to the username step
    static func verifySignupCode(
        draftID: UUID, // Identifies which signup draft is attempting verification.
        submittedCode: String, // Raw user-entered code that must be sanitized and bcrypt-verified.
        type: String, // Raw channel value that must normalize to "email" or "phone".
        req: Request // Needed for request-scoped database access.
    ) async throws -> SignupVerifyCodeResponseDTO {

        let normalizedCode = submittedCode.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental boundary whitespace so copied codes behave predictably.
        guard normalizedCode.isEmpty == false else { // Reject empty codes before touching the database.
            try await req.application.auditService.record(AuditDescriptor(action: "auth.signup.verification", targetType: "signup_draft", targetID: draftID.uuidString, result: "failure", reasonCode: "missing_code"), on: req)
            throw Abort(.badRequest, reason: "Verification code is required.") // Client sent an invalid boundary payload.
        }

        let normalizedType = try VerificationPolicyService.requireSupportedVerificationType(type) // Normalize and validate the verification channel once so all downstream logic uses one canonical value.

        let challengeType: SignupVerificationChallengeType = normalizedType == VerificationPolicyService.emailType ? .email : .phone // Convert the normalized string into the enum used by the challenge table.

        return try await req.db.transaction { database in // Use one transaction so challenge and draft updates succeed or fail together.

            let now = Date() // Capture a single current timestamp so all checks and mutations are internally consistent inside this transaction.

            guard let draft = try await SignupDraft.find(draftID, on: database) else { // Load the draft first because all further verification work depends on it.
                throw Abort(.notFound, reason: "Signup draft not found.") // Cannot verify a draft that does not exist.
            }

            guard draft.status == .awaitingIdentifierVerification else { // Only drafts waiting on identifier verification may consume a code.
                throw Abort(.conflict, reason: "Draft is not awaiting identifier verification.") // Prevent replaying this endpoint after the flow has moved on.
            }

            guard draft.expiresAt > now else { // Expired drafts must not continue through signup.
                throw Abort(.gone, reason: "Signup draft expired.") // Tell the client the draft is no longer usable.
            }

            if challengeType == .email { // Email verification path must correspond to a stored email draft.
                guard let email = draft.email?.trimmingCharacters(in: .whitespacesAndNewlines), email.isEmpty == false else { // Ensure draft state still has a real email destination.
                    throw Abort(.conflict, reason: "Draft email is missing.") // Defensive integrity check against bad persisted state.
                }
            }

            if challengeType == .phone { // Phone verification path must correspond to a stored phone draft.
                guard let phone = draft.phone?.trimmingCharacters(in: .whitespacesAndNewlines), phone.isEmpty == false else { // Ensure draft state still has a real phone destination.
                    throw Abort(.conflict, reason: "Draft phone is missing.") // Defensive integrity check against bad persisted state.
                }
            }

            guard let challenge = try await SignupVerificationChallenge.query(on: database) // Load the newest still-open challenge for this draft and channel.
                .filter(\.$signupDraft.$id == draftID) // Restrict lookup to the current signup draft.
                .filter(\.$type == challengeType) // Restrict lookup to the requested verification channel.
                .filter(\.$verifiedAt == nil) // Only an unverified challenge is eligible to be completed now.
                .sort(\.$createdAt, .descending) // Prefer the newest challenge in case older ones still exist historically.
                .first() else { // If none exists, the client is trying to verify against an unavailable challenge bucket.
                throw Abort(.notFound, reason: "Verification challenge not found.") // The draft has no open challenge for this channel.
            }

            guard challenge.expiresAt > now else { // Expired OTP challenges must not be accepted.
                throw Abort(.gone, reason: "Verification code expired.") // Client must request another challenge instead.
            }

            guard challenge.attemptCount < challenge.maxAttempts else { // Enforce a hard server-side attempt ceiling for abuse resistance.
                throw Abort(.tooManyRequests, reason: "Maximum verification attempts exceeded.") // Further attempts must be blocked.
            }

            let codeMatches = try Bcrypt.verify( // Compare the sanitized user-entered code against the stored hash.
                normalizedCode, // Plaintext candidate typed by the user.
                created: challenge.codeHash // Stored bcrypt hash created at challenge generation time.
            )

            guard codeMatches else { // Failed code submissions still mutate state because attempts must be consumed.
                challenge.attemptCount += 1 // Burn one allowed attempt so brute-force behavior is bounded.
                draft.lastInteractedAt = now // Record that the user interacted with the draft even though verification failed.
                try await challenge.save(on: database) // Persist the incremented attempt count inside the same transaction.
                try await draft.save(on: database) // Persist updated last interaction timestamp for cleanup/resume accuracy.
                await recordSignupVerificationAudit(
                    req: req,
                    descriptor: AuditDescriptor(
                        action: "auth.signup.verification",
                        targetType: "signup_draft",
                        targetID: draftID.uuidString,
                        result: "failure",
                        reasonCode: "invalid_code",
                        metadata: ["channel": normalizedType]
                    )
                )
                throw Abort(.unauthorized, reason: "Invalid verification code.") // Tell the client the submitted code was wrong.
            }

            challenge.verifiedAt = now // Mark the challenge complete so it cannot be reused.
            draft.lastInteractedAt = now // Record activity because the draft is successfully progressing.

            if challengeType == .email { // Successful email verification should only mutate the email verified flag.
                draft.emailVerified = true // Mark the draft's email as verified.
            }

            if challengeType == .phone { // Successful phone verification should only mutate the phone verified flag.
                draft.phoneVerified = true // Mark the draft's phone as verified.
            }

            draft.status = .identifierVerified // Advance the draft lifecycle because identifier verification is now complete.
            draft.currentStep = "username" // Move the flow pointer to the username screen.

            try await challenge.save(on: database) // Persist challenge completion before returning.
            try await draft.save(on: database) // Persist draft advancement before returning.
            await recordSignupVerificationAudit(
                req: req,
                descriptor: AuditDescriptor(
                    action: "auth.signup.verification",
                    targetType: "signup_draft",
                    targetID: draftID.uuidString,
                    result: "success",
                    after: ["status": draft.status.rawValue, "current_step": draft.currentStep],
                    metadata: ["channel": normalizedType]
                )
            )

            return SignupVerifyCodeResponseDTO( // Return minimal continuation data for the client routing layer.
                draftId: draftID, // Echo the authoritative draft identifier for client continuity.
                identifierVerified: true, // Explicitly tell the client the identifier gate is now satisfied.
                nextStep: "username" // Tell the client exactly which step should render next.
            )
        }
    }

    // MARK: - Signup Draft Resend Verification Code

    /// Resends a signup draft verification code for the requested channel.
    ///
    /// Behavior:
    /// - validates the draft still exists and is still in identifier-verification stage
    /// - validates the requested channel matches draft state
    /// - enforces resend cooldown using the newest active challenge
    /// - deletes older open challenges for the same draft/channel
    /// - creates and stores one fresh challenge
    /// - sends the raw code over the correct delivery channel
    /// - returns authoritative cooldown and expiry timestamps for the frontend
    static func resendSignupCode(
        draftID: UUID, // Identifies which signup draft is requesting a replacement verification challenge.
        type: String, // Raw requested verification channel that must normalize to "email" or "phone".
        req: Request // Needed for request-scoped database access, application services, and transport dependencies.
    ) async throws -> SignupResendCodeResponseDTO { // Returns the timing data the frontend needs for cooldown and expiration UI.

        let normalizedType = try VerificationPolicyService.requireSupportedVerificationType(type) // Normalize and validate the verification channel once so all downstream logic uses one canonical value.

        let challengeType: SignupVerificationChallengeType = normalizedType == VerificationPolicyService.emailType ? .email : .phone // Convert string input into the enum used by persistence.

        let now = Date() // Capture one consistent server timestamp so cooldown and expiry math use a single source of truth.
        let resendAfter = now.addingTimeInterval(VerificationPolicyService.resendCooldown) // Cooldown policy mirrors the existing verification resend pacing.
        let expiresAt = CodeGenerator.defaultExpiry() // Reuse centralized OTP expiry policy so signup and normal verification stay consistent.

        return try await req.db.transaction { database in // Use one transaction so cleanup, insert, and draft touch updates remain atomic.

            guard let draft = try await SignupDraft.find(draftID, on: database) else { // Load the draft first because resend is always draft-scoped.
                throw Abort(.notFound, reason: "Signup draft not found.") // Missing draft means the client is trying to continue an invalid or dead flow.
            }

            guard draft.status == .awaitingIdentifierVerification else { // Resend should only be legal while the draft is still waiting for identifier verification.
                throw Abort(.conflict, reason: "Draft is not awaiting identifier verification.") // Prevent resending once the flow has already moved past this step.
            }

            guard draft.expiresAt > now else { // Expired drafts must not continue through resend or verification.
                throw Abort(.gone, reason: "Signup draft expired.") // Tell the client the draft must be restarted.
            }

            let destination: String // The actual email or phone destination used by outbound delivery.

            if challengeType == .email { // Email resend must map to a non-empty draft email.
                guard let email = draft.email?.trimmingCharacters(in: .whitespacesAndNewlines), email.isEmpty == false else { // Ensure persisted draft state still contains a usable email destination.
                    throw Abort(.conflict, reason: "Draft email is missing.") // Defensive integrity check against inconsistent persisted state.
                }
                destination = email // Use the normalized persisted email as the outbound destination.
            } else { // Phone resend must map to a non-empty draft phone.
                guard let phone = draft.phone?.trimmingCharacters(in: .whitespacesAndNewlines), phone.isEmpty == false else { // Ensure persisted draft state still contains a usable phone destination.
                    throw Abort(.conflict, reason: "Draft phone is missing.") // Defensive integrity check against inconsistent persisted state.
                }
                destination = phone // Use the normalized persisted phone as the outbound destination.
            }

            if let latestOpenChallenge = try await SignupVerificationChallenge.query(on: database) // Query the newest currently open challenge for cooldown enforcement.
                .filter(\.$signupDraft.$id == draftID) // Restrict lookup to this exact signup draft.
                .filter(\.$type == challengeType) // Restrict lookup to the requested verification channel.
                .filter(\.$verifiedAt == nil) // Only still-open challenges should influence resend behavior.
                .sort(\.$createdAt, .descending) // Newest first because cooldown should be based on the latest issuance.
                .first() { // Only the newest open challenge matters for cooldown pacing.

                if latestOpenChallenge.resendAfter > now { // If resendAfter is still in the future, this resend request is too early.
                    throw Abort(.tooManyRequests, reason: "Verification cooldown active.") // Prevent spam abuse and provider overuse.
                }
            }

            let staleOpenChallenges = try await SignupVerificationChallenge.query(on: database) // Query all open challenges for cleanup before creating the fresh one.
                .filter(\.$signupDraft.$id == draftID) // Restrict cleanup to this draft only.
                .filter(\.$type == challengeType) // Restrict cleanup to this channel only so email and phone do not collide.
                .filter(\.$verifiedAt == nil) // Only open challenges should be removed because verified history can remain intact.
                .all() // Fetch all matching stale rows so they can be deleted one by one.

            for staleOpenChallenge in staleOpenChallenges { // Iterate each stale open challenge so only one fresh active challenge remains afterward.
                try await staleOpenChallenge.delete(on: database) // Delete stale challenge to remove replay ambiguity and keep one authoritative code active.
            }

            let rawCode = try CodeGenerator.makeNumericCode() // Generate the fresh numeric OTP for this signup resend.
            let codeHash = try Bcrypt.hash(rawCode) // Hash the OTP before persistence so plaintext code never reaches the database.
            let destinationHash = try Bcrypt.hash(destination) // Hash the draft destination because the signup challenge model requires destinationHash.

            let challenge = SignupVerificationChallenge( // Build the fresh signup-draft challenge using the current model initializer shape.
                signupDraftID: draftID, // Bind the challenge to the active signup draft.
                type: challengeType, // Persist which channel this resend belongs to.
                destinationHash: destinationHash, // Persist the hashed destination as required by the model.
                codeHash: codeHash, // Persist only the hashed OTP.
                attemptCount: 0, // Fresh challenge starts with zero used attempts.
                maxAttempts: VerificationPolicyService.maxAttempts, // Preserve the current brute-force ceiling.
                resendAfter: resendAfter, // Persist the resend cooldown boundary.
                expiresAt: expiresAt, // Persist the code expiration timestamp.
                verifiedAt: nil // Fresh resend challenge starts unverified.
            )

            try await challenge.save(on: database) // Persist the fresh challenge before sending so server state remains authoritative.

            draft.lastInteractedAt = now // Record user activity because resend is meaningful engagement with the draft.
            try await draft.save(on: database) // Persist activity touch for resume/cleanup accuracy.

            if challengeType == .email { // Email delivery path for signup draft resend.
                let queue = JobQueue(app: req.application) // Reuse the existing async email delivery pattern already used elsewhere in the file.
                queue.enqueue( // Enqueue work so request latency is not dominated by provider round-trip time.
                    EmailVerificationJob( // Reuse the existing email verification job rather than duplicating outbound email logic.
                        email: destination, // Send to the persisted draft email destination.
                        code: rawCode // Pass raw OTP only to the delivery layer because only the recipient should receive it in plaintext.
                    )
                )
            } else { // SMS delivery path for signup draft resend.
                let smsService = SMSService(client: req.client) // Build SMS service from the request-scoped client so transport remains injectable/testable.
                try await smsService.sendVerificationCode( // Send the fresh OTP through the SMS provider path.
                    to: destination, // Send to the persisted draft phone destination.
                    code: rawCode // Pass raw OTP only to the delivery layer because only the recipient should receive it in plaintext.
                )
            }

            return SignupResendCodeResponseDTO( // Return authoritative timer data so the frontend does not guess cooldown/expiry times.
                draftId: draftID, // Echo draft identity so the client can keep flow continuity stable.
                expiresAt: expiresAt, // Frontend uses this to render the live expiration countdown.
                resendAvailableAt: resendAfter // Frontend uses this to render resend cooldown and button enabled state.
            )
        }
    }
}

private extension VerificationService {
    static func recordSignupVerificationAudit(req: Request, descriptor: AuditDescriptor) async {
        do {
            try await req.application.auditService.record(descriptor, on: req)
        } catch {
            req.logger.warning("audit emit failed for \(descriptor.action): \(error)")
        }
    }
}
