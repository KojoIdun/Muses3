import Foundation // Needed for Date handling and character-category inspection used by signup password persistence.
import Fluent // Needed for Fluent queries and persistence of SignupDraft during password attachment.
import Vapor // Needed for Request, Abort, and Bcrypt used by server-side password policy enforcement and hashing.

/// Service responsible only for signup password validation and persistence.
///
/// This service owns:
/// - server-authoritative password policy enforcement
/// - password hashing
/// - attaching passwordHash to the signup draft
/// - advancing the signup draft to the display-name step
///
/// It intentionally does not own:
/// - login
/// - signup draft creation
/// - username reservation
/// - verification confirmation flows
struct SignupPasswordService { // Stateless namespace-style service is appropriate because all work is request-scoped.

    // MARK: - Constants

    /// Minimum password length currently allowed by signup policy.
    private static let minimumPasswordLength = 8 // Current UX and server rule require at least 8 characters before password is acceptable.

    /// Maximum password length currently allowed by signup policy.
    private static let maximumPasswordLength = 32 // Current client password field hard-caps at 32, so server should remain aligned.

    // MARK: - Signup Password

    /// Validates and stores a password for an in-progress signup draft.
    ///
    /// Behavior:
    /// - validates password against server policy
    /// - hashes password before persistence
    /// - stores passwordHash on the signup draft
    /// - advances the draft to the display-name step
    static func signupPassword(
        request: SignupPasswordRequestDTO,
        req: Request
    ) async throws -> SignupPasswordResponseDTO {

        let db = req.db // Capture request-scoped database handle once so all draft work stays in one request context.
        let now = Date() // Capture current time once so draft activity timestamps remain internally consistent.

        let sanitizedPassword = request.password.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so copied passwords behave consistently with current product policy.

        try validatePassword(sanitizedPassword) // Enforce server-authoritative password rules before any hashing or persistence happens.

        guard let draft = try await SignupDraft.find(request.draftId, on: db) else { // Password attachment is draft-bound, so the draft must exist.
            throw Abort(.notFound, reason: "Signup draft not found.") // Not found reflects a missing or invalid draft reference cleanly.
        }

        guard draft.status != .expired else { // Expired drafts must not continue accepting password input.
            throw Abort(.gone, reason: "Signup draft has expired.") // Gone accurately reflects a once-valid resource that is no longer usable.
        }

        guard draft.status != .completed else { // Completed drafts should not re-enter the password step.
            throw Abort(.conflict, reason: "Signup draft is already completed.") // Conflict prevents mutating a finished draft improperly.
        }

        let passwordHash = try Bcrypt.hash(sanitizedPassword) // Hash password before persistence so plaintext secrets never reach the database.

        draft.passwordHash = passwordHash // Persist only the password hash so later account promotion can use server-authoritative credentials safely.
        draft.currentStep = "display_name" // Advance the draft because password step is now complete.
        draft.lastInteractedAt = now // Refresh activity timestamp so the draft remains active after successful password submission.

        try await draft.save(on: db) // Save all changes before returning success so next-step progression is authoritative.

        return SignupPasswordResponseDTO(
            draftId: request.draftId, // Return the same authoritative draft identity the client is already carrying.
            nextStep: "display_name" // Tell the client the next expected step after successful password submission.
        )
    }

    // MARK: - Password Validation

    /// Validates password strength according to the current signup policy.
    ///
    /// The server remains authoritative even if the client already validates locally.
    private static func validatePassword(_ password: String) throws {

        guard password.isEmpty == false else { // Empty passwords must be rejected immediately before deeper rule evaluation.
            throw Abort(.badRequest, reason: "Password is required.") // User-safe boundary failure keeps correction straightforward.
        }

        guard password.count >= minimumPasswordLength else { // Minimum length requirement prevents trivially weak passwords from entering the system.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one requirements-style message for composition failures.
        }

        guard password.count <= maximumPasswordLength else { // Maximum length keeps server behavior aligned with the active client field cap.
            throw Abort(.badRequest, reason: "Password is too long.") // Separate overflow reason keeps max-length failures easy to diagnose.
        }

        guard containsUppercaseCharacter(password) else { // Require at least one uppercase character to satisfy current password policy.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Consolidated requirements message keeps server/client wording stable.
        }

        guard containsLowercaseCharacter(password) else { // Require at least one lowercase character to satisfy current password policy.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Consolidated requirements message keeps server/client wording stable.
        }

        guard containsNumericCharacter(password) else { // Require at least one digit to satisfy current password policy.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Consolidated requirements message keeps server/client wording stable.
        }

        guard containsSymbolCharacter(password) else { // Require at least one symbol or punctuation character to satisfy current password policy.
            throw Abort(.badRequest, reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Consolidated requirements message keeps server/client wording stable.
        }
    }

    /// Returns true when the candidate contains at least one uppercase character.
    private static func containsUppercaseCharacter(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so category checks remain deterministic for server policy logic.
            CharacterSet.uppercaseLetters.contains(scalar) // One uppercase scalar is enough to satisfy this rule.
        }
    }

    /// Returns true when the candidate contains at least one lowercase character.
    private static func containsLowercaseCharacter(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so category checks remain deterministic for server policy logic.
            CharacterSet.lowercaseLetters.contains(scalar) // One lowercase scalar is enough to satisfy this rule.
        }
    }

    /// Returns true when the candidate contains at least one numeric character.
    private static func containsNumericCharacter(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so numeric checks remain deterministic for server policy logic.
            CharacterSet.decimalDigits.contains(scalar) // One decimal digit is enough to satisfy this rule.
        }
    }

    /// Returns true when the candidate contains at least one symbol or punctuation character.
    private static func containsSymbolCharacter(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so symbol checks remain deterministic for server policy logic.
            CharacterSet.symbols.contains(scalar) || CharacterSet.punctuationCharacters.contains(scalar) // Treat either symbols or punctuation as satisfying the symbol requirement.
        }
    }
}