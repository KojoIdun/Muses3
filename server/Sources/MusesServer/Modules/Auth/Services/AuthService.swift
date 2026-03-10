import Foundation // Needed for Date math, UUID generation, string trimming, and general value handling used across login and signup-start flows.
import Fluent // Needed for Fluent queries and persistence of User, Session, SignupDraft, and SignupVerificationChallenge models.
import Vapor // Needed for Request, Abort, Bcrypt, and request-scoped dependencies like req.db and req.client.

/// Service responsible for core authentication entry behavior.
///
/// This service currently owns:
/// - login credential verification
/// - decision of whether verification is required
/// - direct session issuance for fully verified users
/// - signup draft creation
/// - signup draft-bound verification challenge creation
///
/// Verification-specific behavior for the existing user verification flow
/// still stays in `VerificationService`.
struct AuthService { // Stateless namespace-style service is appropriate because logic is request-scoped and no mutable shared state is stored.

    // MARK: - Constants

    /// Minimum allowed age for signup.
    ///
    /// IMPORTANT:
    /// This is a temporary policy constant until you finalize the exact age rule.
    /// Change this in one place later rather than scattering age numbers throughout the codebase.
    private static let minimumAllowedAgeYears = 13 // Placeholder policy value used to prevent underage account creation until final product/legal policy is confirmed.

    /// Draft lifetime for abandoned or incomplete signup attempts.
    ///
    /// This must be long enough to support a realistic multi-screen signup flow
    /// but short enough that dropped signups are cleaned up automatically.
    private static let draftLifetime: TimeInterval = 60 * 60 * 24 // 24 hours keeps resume possible while ensuring dropped signups expire.

    /// Server-side resend cooldown for signup draft verification challenges.
    ///
    /// This should stay aligned with client countdown UX and future resend endpoints.
    private static let signupChallengeResendCooldown: TimeInterval = 30 // 30 seconds reduces provider abuse and resend spam.

    /// Temporary lock duration for accepted signup usernames.
    /// This prevents two in-progress drafts from racing for the same username
    /// between the check step and the later final account-promotion step.
    private static let usernameReservationLifetime: TimeInterval = 60 * 15 // 15 minutes is long enough for the next screens while still releasing abandoned names quickly.

    /// Minimum username length currently allowed by signup policy.
    private static let minimumUsernameLength = 3 // Small lower bound keeps names usable while avoiding trivially short identifiers.

    /// Maximum username length currently allowed by signup policy.
    private static let maximumUsernameLength = 30 // Reasonable ceiling prevents abusive or unwieldy usernames.

    /// Minimum password length allowed during signup.
    private static let minimumPasswordLength = 8

    /// Maximum password length allowed during signup.
    private static let maximumPasswordLength = 32
    // MARK: - LOGIN

    /// Attempts login using username + password.
    ///
    /// Behavior:
    /// - invalid credentials => unauthorized
    /// - exactly one available unverified channel => send code on that channel and return verificationRequired + verificationType
    /// - multiple available unverified channels => return verificationRequired + availableVerificationTypes, but do NOT send a code yet
    /// - no verification needed => issue session immediately
    static func login(
        request: LoginRequestDTO,
        req: Request
    ) async throws -> LoginResponseDTO {

        let db = req.db // Capture request-scoped database handle once so all DB work stays in the same request context.

        // MARK: Input sanitization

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

        // MARK: Fetch user

        guard let user = try await User.query(on: db) // Query the user table using the normalized username.
            .filter(\.$username == normalizedUsername) // Restrict lookup to the exact normalized username.
            .first() else { // Missing user is intentionally handled the same as wrong password.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Generic unauthorized prevents account enumeration.
        }

        // MARK: Verify password

        let passwordMatches = try PasswordHasher.verify( // Use centralized password verification so hashing policy stays consistent across the app.
            plaintext: password, // Compare the sanitized password input.
            hash: user.passwordHash // Compare against the persisted password hash.
        )

        guard passwordMatches else { // Stop login immediately if the password does not match.
            throw Abort(.unauthorized, reason: "Invalid credentials.") // Same generic error avoids telling attackers which part failed.
        }

        // MARK: Ensure persisted identity exists

        guard let userId = user.id else { // Persisted user identity must exist before any session or verification work can continue.
            throw Abort(.internalServerError, reason: "User record missing id.") // Internal error reflects corrupt or incomplete persisted state.
        }

        // MARK: Determine available verification channels

        var availableVerificationTypes: [String] = [] // Collect every currently usable unverified verification channel for this user.

        if let email = user.email, email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false, user.emailVerified == false {
            availableVerificationTypes.append("email") // Email is available because the user has a non-empty email and it is not yet verified.
        }

        if let phone = user.phone, phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false, user.phoneVerified == false {
            availableVerificationTypes.append("phone") // Phone is available because the user has a non-empty phone and it is not yet verified.
        }

        // MARK: Multiple channels available → user must choose

        if availableVerificationTypes.count > 1 { // If more than one channel is available, the client must ask the user which one they want to verify with.

            return LoginResponseDTO(
                userId: userId, // Client needs the user ID so the next step can start verification for the selected channel.
                token: nil, // No session token is issued until verification completes.
                verificationRequired: true, // Login is blocked on verification.
                verificationType: nil, // No single channel is chosen yet because the user must choose first.
                availableVerificationTypes: availableVerificationTypes // Provide the full set of currently available verification methods.
            )
        }

        // MARK: Exactly one channel available → auto-start verification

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

        // MARK: No verification needed → create session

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

    // MARK: - SIGNUP START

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
        let resendAfter = now.addingTimeInterval(signupChallengeResendCooldown) // Compute resend cooldown boundary so immediate repeated requests can be throttled.
        let draftExpiresAt = now.addingTimeInterval(draftLifetime) // Compute draft expiration so dropped signups can be cleaned up automatically.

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
            maxAttempts: 5, // Reuse the same sensible bounded-attempt policy used elsewhere in auth.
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
            nextStep: "verify_identifier" // Tell the client the immediate next screen so routing remains deterministic.
        )
    }

        // MARK: - SIGNUP USERNAME CHECK
    
    /// Validates, checks, and temporarily reserves a username for an existing signup draft.
    ///
    /// Behavior:
    /// - requires the draft to exist and already have identifier verification completed
    /// - sanitizes and normalizes the proposed username
    /// - enforces format rules
    /// - ensures no real user already owns it
    /// - clears expired reservations globally
    /// - updates the current draft's existing reservation if one already exists
    /// - creates a reservation only when the draft does not already have one
    /// - stores username + normalized username on the draft
    /// - advances current step to password
    static func signupUsernameCheck(
        request: SignupUsernameCheckRequestDTO, // Typed DTO decoded by the controller so boundary input stays explicit and testable.
        req: Request // Request is needed for request-scoped database access and transaction control.
    ) async throws -> SignupUsernameCheckResponseDTO { // Returns the typed response consumed by the frontend username step.
    
        try await req.db.transaction { database in // Use one transaction so reservation mutation and draft mutation remain atomic and cannot drift apart.
    
            let now = Date() // Capture one consistent timestamp so all expiration comparisons and writes use the same server time.
            let reservationExpiresAt = now.addingTimeInterval(usernameReservationLifetime) // Compute the new reservation lifetime once so all writes stay aligned.
    
            guard let draft = try await SignupDraft.find(request.draftId, on: database) else { // Load the target signup draft first because username reservation is always draft-scoped.
                throw Abort(.notFound, reason: "Signup draft not found.") // Missing draft means the client is trying to continue a dead or invalid signup flow.
            }
    
            guard draft.status == .identifierVerified else { // Username selection is only legal after the identifier has already been verified.
                throw Abort(.conflict, reason: "Draft is not ready for username selection.") // Prevent the client from skipping forward in the signup pipeline.
            }
    
            guard draft.currentStep == "username" || draft.currentStep == "password" else { // Allow the normal username step and an idempotent retry after password transition.
                throw Abort(.conflict, reason: "Draft is not on the username step.") // Protect ordered progression through the vertical signup pipeline.
            }
    
            guard draft.expiresAt > now else { // Expired drafts should never continue mutating reservation or signup state.
                throw Abort(.gone, reason: "Signup draft expired.") // Tell the client the draft is no longer usable and must be restarted.
            }
    
            let sanitizedUsername = sanitizeUsername(request.username) // Sanitize the user-facing username first so invalid raw input never touches persistence.
            let normalizedUsername = normalizeUsernameForLookup(sanitizedUsername) // Compute the canonical uniqueness representation used for reservation and lookup.
    
            try validateUsernameRules( // Enforce all current username policy rules before any database reservation work happens.
                visibleUsername: sanitizedUsername, // Pass the user-facing sanitized value so visible policy checks run on the saved text.
                normalizedUsername: normalizedUsername // Pass the canonical normalized value so uniqueness/punctuation rules run on the actual lookup form.
            )
    
            try await UsernameReservation.query(on: database) // Clean up dead reservations before availability checks so abandoned usernames can be reused.
                .filter(\.$expiresAt <= now) // Select only rows whose reservation window has already expired.
                .delete() // Remove expired rows so stale locks do not incorrectly block fresh drafts.
    
            let existingUser = try await User.query(on: database) // Real users must always take precedence over signup drafts.
                .filter(\.$username == normalizedUsername) // Match on the canonical username value used by your current login lookup behavior.
                .first() // Only existence matters because committed ownership is binary here.
    
            guard existingUser == nil else { // If a real account already owns the name, the signup draft must not reserve it.
                throw Abort(.conflict, reason: "Username is not available.") // Keep the response generic so the server does not leak ownership details.
            }
    
            let reservationForDraft = try await UsernameReservation.query(on: database) // Look up whether this exact draft already owns a reservation row.
                .filter(\.$signupDraft.$id == request.draftId) // Match by draft because the schema guarantees at most one reservation per draft.
                .first() // Only one row can exist because signup_draft_id is unique in the reservation table.
    
            let reservationForUsername = try await UsernameReservation.query(on: database) // Look up whether the target username is already reserved by any live draft.
                .filter(\.$usernameNormalized == normalizedUsername) // Match on canonical normalized username because reservation uniqueness is enforced on this field.
                .first() // Only one row can exist because username_normalized is unique in the reservation table.
    
            if let reservationForDraft { // This draft already owns a reservation row, so we must update it instead of inserting another one.
    
                if let reservationForUsername, reservationForUsername.$signupDraft.id != request.draftId { // Another draft already owns the requested username.
                    throw Abort(.conflict, reason: "Username is not available.") // Do not leak who owns it; just report unavailability.
                }
    
                reservationForDraft.username = sanitizedUsername // Refresh the stored visible username so the reservation row matches current accepted input.
                reservationForDraft.usernameNormalized = normalizedUsername // Refresh the canonical username so the reservation row matches current lookup semantics.
                reservationForDraft.expiresAt = reservationExpiresAt // Extend the reservation because the user is actively progressing through signup.
                try await reservationForDraft.save(on: database) // Save the updated existing row so we do not violate the unique signup_draft_id constraint.
    
            } else { // This draft does not yet own any reservation row, so a new insert may be legal.
    
                if let reservationForUsername, reservationForUsername.$signupDraft.id != request.draftId { // Another draft already owns the requested username.
                    throw Abort(.conflict, reason: "Username is not available.") // Generic conflict keeps enumeration resistance stronger.
                }
    
                let reservation = UsernameReservation( // Build a brand-new reservation only when this draft truly has no existing reservation row.
                    signupDraftID: request.draftId, // Bind the reservation to the current signup draft because reservation ownership is draft-scoped.
                    username: sanitizedUsername, // Store the accepted visible username so the server can echo it back and preserve user-facing form.
                    usernameNormalized: normalizedUsername, // Store the canonical uniqueness value so future checks and constraints remain deterministic.
                    expiresAt: reservationExpiresAt // Store the active reservation timeout so abandoned names are eventually released automatically.
                )
    
                try await reservation.save(on: database) // Insert the first reservation row for this draft now that both uniqueness checks passed.
            }
    
            draft.username = sanitizedUsername // Persist the accepted visible username onto the draft so later signup steps can continue from stable draft state.
            draft.usernameNormalized = normalizedUsername // Persist the canonical username onto the draft so promotion to real user stays deterministic.
            draft.currentStep = "password" // Advance the draft to password because username selection has now succeeded server-side.
            try await draft.save(on: database) // Save the updated draft inside the same transaction so reservation and draft step stay in sync.
    
            return SignupUsernameCheckResponseDTO(
                draftId: request.draftId, // Current DTO requires the active draft id so the client can preserve continuity.
                username: sanitizedUsername, // Current DTO requires the accepted visible username so the client can reflect server truth.
                normalizedUsername: normalizedUsername, // Current DTO still requires the canonical reserved username.
                isAvailable: true, // Username is now valid and reserved for this draft.
                nextStep: "password", // Username success advances signup to password.
                reservationExpiresAt: reservationExpiresAt // Current DTO requires the reservation expiry timestamp for client state/timer awareness.
            )
        }
    }

        // MARK: - SIGNUP PASSWORD

    /// Stores a validated password hash on an existing signup draft and advances the flow to display-name.
    static func signupPassword(
        request: SignupPasswordRequestDTO, // Typed DTO decoded by the controller so boundary input stays explicit and testable.
        req: Request // Needed for request-scoped database access.
    ) async throws -> SignupPasswordResponseDTO { // Returns continuation metadata for the next signup screen.

        let sanitizedPassword = request.password.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental edge whitespace so copied passwords behave predictably.

        try validatePassword(sanitizedPassword) // Enforce current password policy before hashing or persistence work.

        return try await req.db.transaction { database in // Keep draft lookup and password-hash persistence atomic.

            let now = Date() // Capture one timestamp so expiry and activity checks stay internally consistent.

            guard let draft = try await SignupDraft.find(request.draftId, on: database) else { // Load the target draft because password storage is always draft-scoped.
                throw Abort(.notFound, reason: "Signup draft not found.") // Missing draft means the client is continuing an invalid or dead signup flow.
            }

            guard draft.status == .identifierVerified else { // Password should only be set after identifier verification is complete.
                throw Abort(.conflict, reason: "Draft is not ready for password.") // Prevent skipping required earlier signup steps.
            }

            guard draft.currentStep == "password" else { // Password write should only occur when the draft is on the password step.
                throw Abort(.conflict, reason: "Draft is not on the password step.") // Keep signup progression ordered and deterministic.
            }

            guard draft.expiresAt > now else { // Expired drafts must not continue mutating signup state.
                throw Abort(.gone, reason: "Signup draft expired.") // Client must restart the signup flow.
            }

            let passwordHash = try PasswordHasher.hash(plaintext: sanitizedPassword) // Hash before persistence so raw passwords never land in the database.

            draft.passwordHash = passwordHash // Persist hashed password on the draft so later promotion can create the real user safely.
            draft.currentStep = "display_name" // Advance flow pointer because password step is now complete.
            draft.lastInteractedAt = now // Record activity so cleanup/resume logic stays accurate.

            try await draft.save(on: database) // Persist password and next-step mutation inside the same transaction.

            return SignupPasswordResponseDTO(
                draftId: request.draftId, // Echo draft identity so the client can preserve flow continuity.
                nextStep: "display_name" // Tell the client exactly which screen should render next.
            )
        }
    }
    
    /// Ensures no real user already owns the provided email.
    private static func ensureEmailIsAvailableForSignup(
        _ email: String,
        on db: any Database
    ) async throws {
        let existingUser = try await User.query(on: db) // Query the real users table because signup drafts must not create duplicate committed accounts.
            .filter(\.$email == email) // Restrict lookup to the exact sanitized email value.
            .first() // Only existence matters for collision handling.

        guard existingUser == nil else { // Stop draft creation if the identifier already belongs to a real account.
            throw Abort(.conflict, reason: "An account already exists for that identifier.") // Conflict expresses identifier ownership collision clearly.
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
            throw Abort(.conflict, reason: "An account already exists for that identifier.") // Conflict expresses identifier ownership collision clearly.
        }
    }

        /// Sanitizes a raw username into the accepted server-side visible form.
    private static func sanitizeUsername(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from copied or pasted usernames.
        let collapsedScalars = trimmed.unicodeScalars.filter { scalar in // Remove invisible formatting/control characters that can create deceptive usernames.
            CharacterSet.controlCharacters.contains(scalar) == false && CharacterSet(charactersIn: "\u{200B}\u{200C}\u{200D}\u{FEFF}").contains(scalar) == false // Strip control and common zero-width characters to avoid spoofing and hard-to-debug equality issues.
        }
        let cleaned = String(String.UnicodeScalarView(collapsedScalars)) // Rebuild the cleaned visible username string from safe scalars only.
        return cleaned // Return sanitized visible username for validation and storage.
    }

    /// Produces the canonical username representation used for uniqueness checks.
    private static func normalizeUsernameForLookup(_ username: String) -> String {
        username.lowercased(with: Locale(identifier: "en_US_POSIX")) // Stable locale-based lowercasing keeps comparisons deterministic across environments.
    }

    /// Enforces username policy rules before the username can be reserved.
    private static func validateUsernameRules(
        visibleUsername: String, // Human-facing sanitized username.
        normalizedUsername: String // Canonical normalized version used for persistence and uniqueness.
    ) throws {
        guard visibleUsername.isEmpty == false else { // Empty usernames are invalid.
            throw Abort(.badRequest, reason: "Username is required.") // Boundary validation failure.
        }

        guard visibleUsername.count >= minimumUsernameLength else { // Too-short usernames reduce usability and namespace quality.
            throw Abort(.badRequest, reason: "Username is too short.") // Tell client current policy rejected the name.
        }

        guard visibleUsername.count <= maximumUsernameLength else { // Excessively long usernames are unwieldy and can become abusive.
            throw Abort(.badRequest, reason: "Username is too long.") // Tell client current policy rejected the name.
        }

        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789._") // Current policy allows lowercase letters, digits, periods, and underscores only.
        let normalizedScalars = normalizedUsername.unicodeScalars // Work at scalar level so allowed-character policy is explicit and deterministic.

        guard normalizedScalars.allSatisfy({ allowed.contains($0) }) else { // Reject unsupported characters before reservation.
            throw Abort(.badRequest, reason: "Username contains invalid characters.") // Current policy is intentionally strict and simple.
        }

        guard normalizedUsername.hasPrefix(".") == false && normalizedUsername.hasPrefix("_") == false else { // Avoid awkward leading punctuation usernames.
            throw Abort(.badRequest, reason: "Username cannot start with punctuation.") // Policy keeps names cleaner and easier to reference.
        }

        guard normalizedUsername.hasSuffix(".") == false && normalizedUsername.hasSuffix("_") == false else { // Avoid awkward trailing punctuation usernames.
            throw Abort(.badRequest, reason: "Username cannot end with punctuation.") // Policy keeps names cleaner and easier to reference.
        }

        guard normalizedUsername.contains("..") == false && normalizedUsername.contains("__") == false else { // Avoid repeated punctuation runs that often look spammy or deceptive.
            throw Abort(.badRequest, reason: "Username cannot contain repeated punctuation.") // Policy keeps namespace cleaner.
        }
    }
    /// Validates password strength according to the current signup policy.
    ///
    /// This policy is enforced on the server because:
    /// - the server must remain the final authority for legal/security rules,
    /// - the client can help the user early, but the client is never the source of truth,
    /// - this keeps signup progression deterministic even if a client is outdated or bypassed.
    private static func validatePassword(_ password: String) throws { // Centralized server-side password policy keeps all signup callers aligned.

        guard password.isEmpty == false else { // Empty passwords must be rejected immediately before any deeper rule evaluation.
            throw Abort(.badRequest, reason: "Password is required.") // Explicit user-safe server reason helps the client surface a clear boundary failure.
        }

        guard password.count >= minimumPasswordLength else { // Minimum length requirement prevents trivially weak passwords from entering the system.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Single consolidated message matches the UX requirement for a requirements-style explanation.
        }

        guard password.count <= maximumPasswordLength else { // Maximum length prevents pathological payloads and keeps hashing/storage behavior bounded.
            throw Abort(.badRequest, reason: "Password is too long.") // Separate long-password reason keeps overflow failures easy to diagnose safely.
        }

        guard containsUppercaseCharacter(password) else { // Require at least one uppercase character so password composition is stronger than length alone.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one consistent requirements message so client copy stays stable.
        }

        guard containsLowercaseCharacter(password) else { // Require at least one lowercase character so composition is balanced and harder to brute force.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one consistent requirements message so the UI can show a single predictable rule summary.
        }

        guard containsNumericCharacter(password) else { // Require at least one digit because the current UX and policy both expect it.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one consolidated message instead of making the user chase multiple server strings.
        }

        guard containsSymbolCharacter(password) else { // Require at least one symbol because the current UX and policy both expect it.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one consolidated message so server and client remain aligned.
        }
    }

    /// Returns true when the candidate contains at least one uppercase character.
    ///
    /// This helper keeps the policy implementation readable and testable.
    private static func containsUppercaseCharacter(_ value: String) -> Bool { // Small helper isolates one specific composition rule so validation stays easy to reason about.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so letter-category checks remain deterministic for server policy logic.
            CharacterSet.uppercaseLetters.contains(scalar) // Accept as soon as one uppercase scalar is found because that fully satisfies this rule.
        }
    }

    /// Returns true when the candidate contains at least one lowercase character.
    ///
    /// This helper keeps the policy implementation readable and testable.
    private static func containsLowercaseCharacter(_ value: String) -> Bool { // Small helper isolates one specific composition rule so validation stays easy to reason about.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so letter-category checks remain deterministic for server policy logic.
            CharacterSet.lowercaseLetters.contains(scalar) // Accept as soon as one lowercase scalar is found because that fully satisfies this rule.
        }
    }

    /// Returns true when the candidate contains at least one numeric character.
    ///
    /// This helper keeps the policy implementation readable and testable.
    private static func containsNumericCharacter(_ value: String) -> Bool { // Small helper isolates one specific composition rule so validation stays easy to reason about.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so numeric-category checks remain deterministic for server policy logic.
            CharacterSet.decimalDigits.contains(scalar) // Accept as soon as one decimal digit is found because that fully satisfies this rule.
        }
    }

    /// Returns true when the candidate contains at least one symbol or punctuation character.
    ///
    /// This helper keeps the policy implementation readable and testable.
    private static func containsSymbolCharacter(_ value: String) -> Bool { // Small helper isolates one specific composition rule so validation stays easy to reason about.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so symbol checks remain deterministic for server policy logic.
            CharacterSet.symbols.contains(scalar) || CharacterSet.punctuationCharacters.contains(scalar) // Treat either symbols or punctuation as satisfying the current symbol requirement.
        }
    }



    








        /// Returns true when the provided birthday satisfies the current minimum age policy.
    private static func isOldEnough(
        birthday: Date, // Birthday supplied by the client and already decoded into a Date.
        relativeTo now: Date // Current server time used as the reference point for age comparison.
    ) -> Bool {
        let calendar = Calendar(identifier: .gregorian) // Use a stable Gregorian calendar so age math remains predictable across environments.
        guard let cutoffDate = calendar.date(byAdding: .year, value: -minimumAllowedAgeYears, to: now) else { // Compute the latest birthdate still allowed under current age policy.
            return false // Fail closed if date math somehow cannot be produced.
        }
        return birthday <= cutoffDate // User is old enough only if birthday is on or before the cutoff date.
    }

    /// Sanitizes and normalizes a boundary email value.
    private static func sanitizeEmail(_ raw: String?) -> String? {
        guard let raw else { return nil } // Preserve nil so callers can distinguish missing values from present ones.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from typed or pasted emails.
        guard trimmed.isEmpty == false else { return nil } // Treat empty-after-trim as absent input.
        return trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase using a stable locale so uniqueness checks stay deterministic.
    }

    /// Sanitizes a boundary phone value into the server's normalized numeric form.
    private static func sanitizePhone(_ raw: String?) -> String? {
        guard let raw else { return nil } // Preserve nil so callers can distinguish missing values from present ones.
        let digits = raw.filter { $0.isNumber } // Keep digits only so punctuation, spaces, and accidental symbols are removed at the boundary.
        guard digits.isEmpty == false else { return nil } // Treat empty-after-filter as absent input.
        return digits // Current server-side normalized phone representation is digit-only.
    }

}