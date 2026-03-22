import Foundation // Needed for Date math, UUID generation, string trimming, locale normalization, and general value handling used by signup draft creation.
import Fluent // Needed for Fluent queries and persistence of User, SignupDraft, and SignupVerificationChallenge models.
import Vapor // Needed for Request, Abort, Bcrypt, and request-scoped dependencies like req.db and req.client.

/// Service responsible only for signup draft creation and initial identifier challenge setup.
///
/// This service owns:
/// - signup start age eligibility checks
/// - signup method validation
/// - identifier sanitization
/// - duplicate real-user identifier prevention
/// - signup draft persistence
/// - draft-bound challenge persistence
/// - first verification delivery kick-off
///
/// It intentionally does not own:
/// - existing-user login
/// - username reservation
/// - password persistence
/// - later verification confirmation flows
struct SignupDraftService { // Stateless namespace-style service is appropriate because all work is request-scoped.

    // MARK: - Signup Start

    /// Starts a new multi-step signup draft.
    ///
    /// Behavior:
    /// - validates age eligibility
    /// - validates chosen method (`email` or `phone`)
    /// - sanitizes the provided identifier
    /// - rejects duplicate existing real-user identifiers
    /// - creates a signup draft
    /// - creates a draft-bound verification challenge
    /// - sends the first verification code immediately
    /// - returns the draft identifier and next step information
    static func signupStart(
        request: SignupStartRequestDTO,
        req: Request
    ) async throws -> SignupStartResponseDTO {

        let db = req.db // Capture request-scoped database handle once so all persistence for this flow stays in one request context.
        let now = Date() // Capture current time once so all derived timestamps in this flow remain internally consistent.

        // MARK: Sanitize and validate method

        let normalizedMethod = request.method // Read the raw method because boundary input is always untrusted.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so copied or malformed values normalize predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase using a stable locale so supported method values compare deterministically.

        guard normalizedMethod == "email" || normalizedMethod == "phone" else { // Only allow the two currently supported signup identifier paths.
            throw Abort(.badRequest, reason: "Unsupported signup method.") // Explicitly reject unimplemented methods instead of silently guessing.
        }

        // MARK: Validate age eligibility

        guard isOldEnough(birthday: request.birthday, relativeTo: now) else { // Stop before draft creation if the birthday does not satisfy current age policy.
            throw Abort(.forbidden, reason: "You do not meet the minimum age requirement.") // Policy rejection prevents underage accounts from entering the signup system.
        }

        // MARK: Sanitize identifier input

        let sanitizedEmail = sanitizeEmail(request.email) // Sanitize email once here so downstream logic does not repeat boundary cleanup.
        let sanitizedPhone = sanitizePhone(request.phone) // Sanitize phone once here so downstream logic uses a normalized destination shape.

        if normalizedMethod == "email" { // Email path requires exactly one valid sanitized email and no phone dependency.

            guard let sanitizedEmail, sanitizedEmail.isEmpty == false else { // Reject missing email when email signup was chosen.
                throw Abort(.badRequest, reason: "Email is required.") // Boundary validation failure is a client error.
            }

            guard sanitizedPhone == nil else { // Reject conflicting alternate identifier payloads so the flow stays deterministic.
                throw Abort(.badRequest, reason: "Phone must not be provided for email signup.") // Explicit error prevents ambiguous signup state.
            }

            try await ensureEmailIsAvailableForSignup( // Prevent real-account identifier collisions before creating a draft.
                sanitizedEmail,
                on: db
            )
        }

        if normalizedMethod == "phone" { // Phone path requires exactly one valid sanitized phone and no email dependency.

            guard let sanitizedPhone, sanitizedPhone.isEmpty == false else { // Reject missing phone when phone signup was chosen.
                throw Abort(.badRequest, reason: "Phone is required.") // Boundary validation failure is a client error.
            }

            guard sanitizedEmail == nil else { // Reject conflicting alternate identifier payloads so the flow stays deterministic.
                throw Abort(.badRequest, reason: "Email must not be provided for phone signup.") // Explicit error prevents ambiguous signup state.
            }

            try await ensurePhoneIsAvailableForSignup( // Prevent real-account identifier collisions before creating a draft.
                sanitizedPhone,
                on: db
            )
        }

        // MARK: Build draft primitives

        let draftToken = UUID().uuidString.lowercased() // Generate an opaque resumable token for this draft using UUID because it is simple, unique, and already available.
        let rawCode = try CodeGenerator.makeNumericCode() // Generate a centralized numeric OTP so challenge format stays consistent across auth flows.
        let codeHash = try Bcrypt.hash(rawCode) // Hash the OTP before persistence so database leaks do not expose usable verification codes.

        let challengeExpiresAt = CodeGenerator.defaultExpiry() // Reuse centralized OTP expiry policy so challenge lifetime stays consistent with the rest of auth.
        let resendAfter = now.addingTimeInterval(AuthPolicy.Verification.resendCooldown) // Compute resend cooldown boundary so immediate repeated requests can be throttled.
        let draftExpiresAt = now.addingTimeInterval(AuthPolicy.Signup.draftLifetime) // Compute draft expiration so dropped signups can be cleaned up automatically.

        let destination = normalizedMethod == "email" ? sanitizedEmail! : sanitizedPhone! // Select the authoritative destination based on the chosen signup method after validation guarantees it exists.
        let destinationHash = try Bcrypt.hash(destination) // Hash the destination before persistence so challenge records do not duplicate sensitive raw identifiers.

        // MARK: Persist draft

        let draft = SignupDraft() // Use the model's empty initializer so this service remains resilient even if the custom initializer evolves later.

        draft.draftToken = draftToken // Store the public resumable token so the client can continue the same draft across screens.
        draft.status = .awaitingIdentifierVerification // A new signup draft starts specifically in identifier-verification pending state.
        draft.signupMethod = normalizedMethod == "email" ? .email : .phone // Persist the chosen identifier path so later steps remain deterministic.
        draft.email = sanitizedEmail // Persist sanitized email only when provided so the draft carries the chosen identifier.
        draft.phone = sanitizedPhone // Persist sanitized phone only when provided so the draft carries the chosen identifier.
        draft.emailVerified = false // New signup drafts begin with email unverified.
        draft.phoneVerified = false // New signup drafts begin with phone unverified.
        draft.birthday = request.birthday // Persist birthday immediately because age-gating is already satisfied and later steps depend on it.
        draft.selectedRoleJSON = nil // No role has been selected yet because role selection occurs later in the signup flow.
        draft.locationPermissionGranted = false // Safe default because location must always be an explicit opt-in later in signup.
        draft.currentStep = "verify_identifier" // Persist next-step pointer so resume logic knows the user should continue at identifier verification.
        draft.lastInteractedAt = now // Record current interaction time so inactivity-based cleanup and resume logic stay accurate.
        draft.expiresAt = draftExpiresAt // Persist hard expiration so abandoned signup data can be deleted automatically.

        try await draft.save(on: db) // Save the draft before creating the challenge so the challenge has a real parent record to reference.

        guard let draftId = draft.id else { // Fluent should have assigned an ID after save; if not, persisted state is unusable.
            throw Abort(.internalServerError, reason: "Signup draft id missing after save.") // Internal failure prevents proceeding with a broken draft reference.
        }

        // MARK: Persist draft-bound verification challenge

        let challenge = SignupVerificationChallenge(
            signupDraftID: draftId, // Bind the challenge to the newly created signup draft so verification remains draft-scoped.
            type: normalizedMethod == "email" ? .email : .phone, // Persist the verification channel so later confirm/resend logic can remain channel-aware.
            destinationHash: destinationHash, // Persist only the hashed destination so raw identifier duplication is minimized.
            codeHash: codeHash, // Persist only the hashed OTP so plaintext code never reaches the database.
            attemptCount: 0, // New challenge starts with zero consumed attempts.
            maxAttempts: AuthPolicy.Verification.maxAttempts, // Reuse the same sensible bounded-attempt policy used elsewhere in auth.
            resendAfter: resendAfter, // Persist resend cooldown so abuse resistance survives across requests.
            expiresAt: challengeExpiresAt, // Persist OTP expiration so server validation remains authoritative.
            verifiedAt: nil // New challenge starts unverified.
        )

        try await challenge.save(on: db) // Save the challenge before transport so the server state remains authoritative even if delivery takes time.

        // MARK: Send first verification message

        if normalizedMethod == "email" { // Email delivery uses the same asynchronous job pattern as the existing verification flow.

            let queue = JobQueue(app: req.application) // Build the queue wrapper from the current Vapor application so email send work can outlive the request.
            queue.enqueue(
                EmailVerificationJob(
                    email: destination, // Pass the sanitized destination so outbound delivery is deterministic and safe.
                    code: rawCode // Pass raw code only to the delivery layer because only the recipient should ever see it in plaintext.
                )
            )
        }

        if normalizedMethod == "phone" { // Phone delivery uses the same SMS service pattern as the existing verification flow.

            let smsService = SMSService(client: req.client) // Build the SMS service from the request-scoped client so transport stays injectable and testable.
            try await smsService.sendVerificationCode(
                to: destination, // Pass the sanitized normalized phone destination so provider calls use deterministic input.
                code: rawCode // Pass raw code only to the delivery layer because only the recipient should ever see it in plaintext.
            )
        }

        // MARK: Return client continuation DTO

        return SignupStartResponseDTO(
            draftId: draftId, // Return the authoritative draft identifier so future client requests can target the same signup draft.
            draftToken: draftToken, // Return the resumable draft token so client-side continuation can remain stable across screens/retries.
            verificationMethod: normalizedMethod, // Tell the client which verification screen/channel is active for this draft.
            nextStep: "verify_identifier", // Tell the client the immediate next screen so routing remains deterministic.
            expiresAt: draftExpiresAt, // Return server-authoritative expiry so clients can restart immediately once this draft times out.
            verificationExpiresAt: challengeExpiresAt,
            resendAvailableAt: resendAfter
        )
    }

    // MARK: - Draft Signup Availability Guards

    /// Ensures no real user already owns the provided email.
    private static func ensureEmailIsAvailableForSignup(
        _ email: String,
        on db: any Database
    ) async throws {
        let existingUser = try await User.query(on: db) // Query the real users table because signup drafts must not create duplicate committed accounts.
            .filter(\.$email == email) // Restrict lookup to the exact sanitized email value.
            .first() // Only existence matters for collision handling.

        guard existingUser == nil else { // Stop draft creation if the identifier already belongs to a real account.
            throw Abort(.conflict, reason: "An account already exists for that email. Please Login") // Conflict expresses identifier ownership collision clearly.
        }
    }

    /// Ensures no real user already owns the provided phone.
    private static func ensurePhoneIsAvailableForSignup(
        _ phone: String,
        on db: any Database
    ) async throws {
        let existingUser = try await User.query(on: db) // Query the real users table because signup drafts must not create duplicate committed accounts.
            .filter(\.$phone == phone) // Restrict lookup to the exact sanitized phone value.
            .first() // Only existence matters for collision handling.

        guard existingUser == nil else { // Stop draft creation if the identifier already belongs to a real account.
            throw Abort(.conflict, reason: "An account already exists for that phone number.\nPlease login.") // Conflict expresses identifier ownership collision clearly.
        }
    }

    // MARK: - Draft Signup Input Helpers

    /// Returns true when the provided birthday satisfies the current minimum age policy.
    private static func isOldEnough(
        birthday: Date,
        relativeTo now: Date
    ) -> Bool {
        let calendar = Calendar(identifier: .gregorian) // Stable Gregorian calendar keeps age calculation deterministic across environments.

        guard let minimumBirthday = calendar.date(byAdding: .year, value: -AuthPolicy.Signup.minimumAllowedAgeYears, to: now) else { // Compute the latest allowed birthdate once from the current server time.
            return false // Fail closed if date arithmetic somehow fails.
        }

        return birthday <= minimumBirthday // User is old enough when their birthday is on or before the cutoff date.
    }

    /// Sanitizes email input at the service boundary.
    private static func sanitizeEmail(_ raw: String?) -> String? {
        guard let raw else { return nil } // Preserve nil when the request did not include email.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so copied input behaves predictably.
        guard trimmed.isEmpty == false else { return nil } // Collapse empty-after-trimming values so downstream logic does not treat blank strings as meaningful identifiers.
        return trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase email because comparisons and uniqueness checks are case-insensitive.
    }

    /// Sanitizes phone input at the service boundary.
    private static func sanitizePhone(_ raw: String?) -> String? {
        guard let raw else { return nil } // Preserve nil when the request did not include phone.
        let digitsOnly = raw.filter(\.isNumber) // Keep digits only so formatting punctuation never leaks into persistence or provider calls.
        guard digitsOnly.isEmpty == false else { return nil } // Collapse empty-after-filtering values so downstream logic does not treat blank strings as meaningful identifiers.
        return digitsOnly // Return canonical digits-only phone representation.
    }
}

// MARK: - Draft Back Navigation

extension SignupDraftService {

    /// Rolls a signup draft back by one step and reverts data captured at the step being left.
    static func moveBackOneStep(
        draftID: UUID,
        req: Request
    ) async throws -> SignupBackResponseDTO {
        try await req.db.transaction { database in

            let now = Date()
            guard let draft = try await SignupDraft.find(draftID, on: database) else {
                throw Abort(.notFound, reason: "Signup draft not found.")
            }

            guard draft.status != .completed else {
                throw Abort(.conflict, reason: "Signup draft is already completed.")
            }

            guard draft.status != .cancelled else {
                throw Abort(.conflict, reason: "Signup draft is cancelled.")
            }

            guard draft.status != .expired, draft.expiresAt > now else {
                draft.status = .expired
                draft.lastInteractedAt = now
                try await draft.save(on: database)
                throw Abort(.gone, reason: "Signup draft has expired.")
            }

            guard let currentStep = SignupStep.from(draft.currentStep) else {
                throw Abort(.internalServerError, reason: "Signup draft step is invalid.")
            }

            switch currentStep {
            case .profile_photo:
                draft.profilePhotoUploadKey = nil
                draft.currentStep = SignupStep.signup_interests.rawValue

            case .guidelines:
                draft.guidelinesVersionAccepted = nil
                draft.guidelinesAcceptedAt = nil
                draft.hasAcceptedTermsConditionsPrivacyPolicy = false
                draft.currentStep = SignupStep.profile_photo.rawValue

            case .signup_interests:
                draft.fashionInterestsJSON = nil
                draft.currentStep = SignupStep.role.rawValue

            case .role:
                draft.selectedRoleJSON = nil
                draft.currentStep = SignupStep.location.rawValue

            case .location:
                draft.locationPermissionGranted = false
                draft.locationCountryCode = nil
                draft.locationRegionCode = nil
                draft.locationCity = nil
                draft.currentStep = SignupStep.display_name.rawValue

            case .display_name:
                draft.displayName = nil
                draft.currentStep = SignupStep.password.rawValue

            case .password:
                draft.passwordHash = nil
                draft.currentStep = SignupStep.username.rawValue

            case .username:
                draft.username = nil
                draft.usernameNormalized = nil
                draft.emailVerified = false
                draft.phoneVerified = false
                draft.status = .awaitingIdentifierVerification
                draft.currentStep = SignupStep.verify_identifier.rawValue

                let reservations = try await UsernameReservation.query(on: database)
                    .filter(\.$signupDraft.$id == draftID)
                    .all()

                for reservation in reservations {
                    try await reservation.delete(on: database)
                }

            case .verify_identifier:
                draft.emailVerified = false
                draft.phoneVerified = false
                draft.status = .inProgress
                draft.currentStep = SignupStep.identifier.rawValue

            case .identifier:
                draft.signupMethod = nil
                draft.email = nil
                draft.phone = nil
                draft.emailVerified = false
                draft.phoneVerified = false
                draft.status = .inProgress
                draft.currentStep = SignupStep.method.rawValue

            case .method:
                draft.signupMethod = nil
                draft.email = nil
                draft.phone = nil
                draft.emailVerified = false
                draft.phoneVerified = false
                draft.status = .inProgress
                draft.currentStep = SignupStep.birthday.rawValue

            case .birthday:
                throw Abort(.conflict, reason: "Signup is already at the first step.")
            }

            draft.lastInteractedAt = now
            try await draft.save(on: database)

            return SignupBackResponseDTO(
                draftId: draftID,
                currentStep: draft.currentStep,
                expiresAt: draft.expiresAt
            )
        }
    }
}
