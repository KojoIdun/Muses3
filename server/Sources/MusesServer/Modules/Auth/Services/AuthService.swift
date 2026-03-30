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
        try await perform(operation: "login", req: req, metadata: [:]) {
            try await LoginService.login(
                request: request,
                req: req
            )
        }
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
        try await perform(operation: "signup_start", req: req, metadata: [:]) {
            try await SignupDraftService.signupStart(
                request: request,
                req: req
            )
        }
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
        request: SignupUsernameCheckRequestDTO,
        req: Request
    ) async throws -> SignupUsernameCheckResponseDTO {
        try await perform(operation: "signup_username_check", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupUsernameService.signupUsernameCheck(
                request: request,
                req: req
            )
        }
    }

        // MARK: - SIGNUP PASSWORD

    /// Stores a validated password hash on an existing signup draft and advances the flow to display-name.
        static func signupPassword(
        request: SignupPasswordRequestDTO,
        req: Request
    ) async throws -> SignupPasswordResponseDTO {
        try await perform(operation: "signup_password", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupPasswordService.signupPassword(
                request: request,
                req: req
            )
        }
    }
        // MARK: - SIGNUP DISPLAY NAME

    /// Stores a validated display name on an existing signup draft and advances the flow to location.
    static func signupDisplayName( // Stable facade keeps controller wiring thin and matches the existing username/password service pattern.
        request: SignupDisplayNameRequestDTO, // Typed DTO carrying the draft id and raw display-name candidate.
        req: Request // Request is needed so the delegated service can use request-scoped dependencies like req.db.
    ) async throws -> SignupDisplayNameResponseDTO { // Returns accepted display-name value plus next-step metadata for the client.
        try await perform(operation: "signup_display_name", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupDisplayNameService.signupDisplayName( // Delegate slice-specific rules to the focused service so AuthService stays a thin orchestration facade.
                request: request, // Pass the decoded DTO exactly once after controller boundary decoding.
                req: req // Pass the current request through so downstream work remains request-scoped.
            )
        }
    }



    /// Rolls the signup draft back by one server-authoritative step and reverts data captured at the exited step.
    static func signupBack(
        request: SignupBackRequestDTO,
        req: Request
    ) async throws -> SignupBackResponseDTO {
        try await perform(operation: "signup_back", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupDraftService.moveBackOneStep(
                draftID: request.draftId,
                req: req
            )
        }
    }



    // MARK: - SIGNUP ROLE

    /// Stores selected role on an existing signup draft and advances the flow to interests.
    static func signupRole(
        request: SignupRoleRequestDTO,
        req: Request
    ) async throws -> SignupRoleResponseDTO {
        try await perform(operation: "signup_role", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupRoleService.signupRole(
                request: request,
                req: req
            )
        }
    }

    // MARK: - SIGNUP INTERESTS

    static func signupInterests(
        request: SignupInterestsRequestDTO,
        req: Request
    ) async throws -> SignupInterestsResponseDTO {
        try await perform(operation: "signup_interests", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupInterestsService.signupInterests(
                request: request,
                req: req
            )
        }
    }

    // MARK: - SIGNUP PROFILE PHOTO

    /// Stores optional profile photo metadata (or explicit skip) and advances the flow to guidelines.
    static func signupProfilePhoto(
        request: SignupProfilePhotoRequestDTO,
        req: Request
    ) async throws -> SignupProfilePhotoResponseDTO {
        try await perform(operation: "signup_profile_photo", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupProfilePhotoService.signupProfilePhoto(
                request: request,
                req: req
            )
        }
    }

    // MARK: - SIGNUP GUIDELINES ACCEPTANCE

    /// Accepts legal checkbox + guidelines, finalizes draft, and promotes to committed user.
    static func signupAcceptGuidelines(
        request: SignupGuidelinesAcceptRequestDTO,
        req: Request
    ) async throws -> SignupGuidelinesAcceptResponseDTO {
        try await perform(operation: "signup_guidelines_accept", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupGuidelinesService.acceptGuidelines(
                request: request,
                req: req
            )
        }
    }

    // MARK: - SIGNUP LOCATION

    /// Stores location permission choice and optional coarse location on an existing signup draft and advances the flow to role.
    static func signupLocation(
        request: SignupLocationRequestDTO,
        req: Request
    ) async throws -> SignupLocationResponseDTO {
        try await perform(operation: "signup_location", req: req, metadata: ["draft_id": request.draftId.uuidString]) {
            try await SignupLocationService.signupLocation(
                request: request,
                req: req
            )
        }
    }
    

    private static func perform<T>(operation: String, req: Request, metadata: [String: String], work: () async throws -> T) async throws -> T {
        let correlation = req.correlationContext
        await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.auth, eventName: "auth.service.operation.started", correlation: correlation, metadata: metadata.merging(["operation": operation]) { _, new in new })
        do {
            let result = try await work()
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.auth, eventName: "auth.service.operation.completed", correlation: correlation, metadata: metadata.merging(["operation": operation]) { _, new in new })
            if operation == "signup_guidelines_accept" {
                await Observability.recordAudit(on: req.application, action: "auth.signup.complete", correlation: correlation, metadata: metadata)
            }
            return result
        } catch {
            let status = (error as? any AbortError)?.status
            let eventName = status == .forbidden ? "auth.service.policy.blocked" : "auth.service.operation.failed"
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.auth, eventName: eventName, severity: status == .forbidden ? .warning : .error, correlation: correlation, metadata: metadata.merging(["operation": operation, "error": String(reflecting: error)]) { _, new in new })
            throw error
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

        guard visibleUsername.count >= AuthPolicy.Signup.minimumUsernameLength else { // Too-short usernames reduce usability and namespace quality.
            throw Abort(.badRequest, reason: "Username is too short.") // Tell client current policy rejected the name.
        }

        guard visibleUsername.count <= AuthPolicy.Signup.maximumUsernameLength else { // Excessively long usernames are unwieldy and can become abusive.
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

        guard password.count >= AuthPolicy.Signup.minimumPasswordLength else { // Minimum length requirement prevents trivially weak passwords from entering the system.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Single consolidated message matches the UX requirement for a requirements-style explanation.
        }

        guard password.count <= AuthPolicy.Signup.maximumPasswordLength else { // Maximum length prevents pathological payloads and keeps hashing/storage behavior bounded.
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
        guard let cutoffDate = calendar.date(byAdding: .year, value: -AuthPolicy.Signup.minimumAllowedAgeYears, to: now) else { // Compute the latest birthdate still allowed under current age policy.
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
