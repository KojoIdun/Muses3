import Foundation // Needed for Date math, Locale normalization, and string handling used by signup username reservation.
import Fluent // Needed for Fluent queries and persistence of SignupDraft and User during username reservation.
import Vapor // Needed for Request and Abort so this service can enforce business rules with proper HTTP semantics.

/// Service responsible only for signup username validation and reservation.
///
/// This service owns:
/// - username sanitization
/// - username rule validation
/// - real-user collision checks
/// - in-progress draft reservation collision checks
/// - attaching the reserved username to the signup draft
/// - advancing the signup draft to the password step
///
/// It intentionally does not own:
/// - login
/// - signup draft creation
/// - password persistence
/// - verification confirmation flows
struct SignupUsernameService { // Stateless namespace-style service is appropriate because all work is request-scoped.

    // MARK: - Constants

    /// Temporary lock duration for accepted signup usernames.
    ///
    /// This prevents two in-progress drafts from racing for the same username
    /// between the username step and the later account-promotion step.
    private static let usernameReservationLifetime: TimeInterval = 60 * 15 // 15 minutes is long enough for the next screens while still releasing abandoned names quickly.

    /// Minimum username length currently allowed by signup policy.
    private static let minimumUsernameLength = 3 // Small lower bound keeps names usable while avoiding trivially short identifiers.

    /// Maximum username length currently allowed by signup policy.
    private static let maximumUsernameLength = 30 // Reasonable ceiling prevents abusive or unwieldy usernames.

    // MARK: - Signup Username Check

    /// Validates and reserves a username for an in-progress signup draft.
    ///
    /// Behavior:
    /// - validates the sanitized username against local server policy
    /// - rejects collisions with real users
    /// - rejects collisions with other active signup drafts
    /// - stores normalized username on the current signup draft
    /// - advances the draft to the password step
    static func signupUsernameCheck(
        request: SignupUsernameCheckRequestDTO,
        req: Request
    ) async throws -> SignupUsernameCheckResponseDTO {

        let db = req.db // Capture request-scoped database handle once so all draft and collision queries stay in the same request context.
        let now = Date() // Capture current time once so reservation-lifetime calculations remain internally consistent.

        let normalizedUsername = sanitizeUsername(request.username) // Normalize boundary input once so all later checks use the same canonical value.

        guard normalizedUsername.isEmpty == false else { // Reject empty username before any database work.
            throw Abort(.badRequest, reason: "Username is required.") // Boundary validation failure is a client error.
        }

        try validateUsernameRules(normalizedUsername) // Enforce server-authoritative username policy before any reservation work occurs.

        // MARK: - Load draft

        guard let draft = try await SignupDraft.find(request.draftId, on: db) else { // Username reservation is draft-bound, so the draft must exist.
            throw Abort(.notFound, reason: "Signup draft not found.") // Not found reflects a missing or invalid draft reference cleanly.
        }

        guard draft.status != .expired else { // Expired drafts must not continue reserving usernames.
            throw Abort(.gone, reason: "Signup draft has expired.") // Gone accurately reflects a once-valid resource that is no longer usable.
        }

        guard draft.status != .completed else { // Completed drafts should not re-enter the username reservation step.
            throw Abort(.conflict, reason: "Signup draft is already completed.") // Conflict prevents reusing a finished draft improperly.
        }

        // MARK: - Check collision with committed users

        let existingUser = try await User.query(on: db) // Query real users first because committed account ownership always takes precedence over drafts.
            .filter(\.$username == normalizedUsername) // Restrict lookup to the exact normalized username value.
            .first() // Only existence matters for collision handling.

        guard existingUser == nil else { // Stop immediately if a real account already owns this username.
            throw Abort(.conflict, reason: "Username is taken.") // Conflict accurately reflects an unavailable unique identifier.
        }

        // MARK: - Check collision with other active drafts

        let reservationCutoff = now.addingTimeInterval(-usernameReservationLifetime) // Only recent active drafts should block reservation; abandoned stale drafts should release names.

        let conflictingDraft = try await SignupDraft.query(on: db) // Query in-progress signup drafts because unfinished signups may temporarily hold names.
            .filter(\.$username == normalizedUsername) // Restrict lookup to the same normalized username.
            .filter(\.$lastInteractedAt >= reservationCutoff) // Only active or recently active drafts should continue blocking the username.
            .filter(\.$id != request.draftId) // Exclude the current draft so the user can re-check the same username safely.
            .first() // Only existence matters for collision handling.

        guard conflictingDraft == nil else { // Stop if another active draft is already holding the name.
            throw Abort(.conflict, reason: "Username is taken.") // Reuse the same user-safe conflict message so drafts and real users behave consistently.
        }

        // MARK: - Reserve username on current draft

        draft.username = normalizedUsername // Persist the normalized reserved username so later steps and final account promotion use server truth.
        draft.currentStep = "password" // Advance the draft because username reservation is now complete.
        draft.lastInteractedAt = now // Update interaction time so this reservation remains fresh and does not get released prematurely.
        draft.expiresAt = max(draft.expiresAt, now.addingTimeInterval(usernameReservationLifetime)) // Extend the draft lifetime at least through the temporary reservation window.

        try await draft.save(on: db) // Save reservation changes before responding so the username lock is authoritative.

        return SignupUsernameCheckResponseDTO(
            draftId: request.draftId, // Return the authoritative draft identity that now owns the username reservation.
            username: normalizedUsername, // Return the accepted username value the server actually reserved.
            normalizedUsername: normalizedUsername, // Return the canonical normalized form used for uniqueness and reservation logic.
            isAvailable: true, // True indicates the username is now reserved for this draft.
            nextStep: "password", // Password is the next expected step after successful username reservation.
            reservationExpiresAt: draft.expiresAt // Return the current reservation/draft expiration so client recovery logic can stay aligned with server truth.
        )
    }

    // MARK: - Username Helpers

    /// Sanitizes username input at the service boundary.
    private static func sanitizeUsername(_ raw: String) -> String {
        let lowered = raw // Begin with raw boundary input because every inbound character must be treated as untrusted.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so copied values behave predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase using a stable locale so uniqueness checks remain deterministic.

        let filtered = lowered.filter { character in // Character-level filtering prevents unsupported characters from persisting into reservation logic.
            character.isLetter || character.isNumber || character == "_" // Current signup policy allows only letters, digits, and underscore.
        }

        return String(filtered.prefix(maximumUsernameLength)) // Cap to maximum length so oversized usernames are normalized safely before validation.
    }

    /// Validates the sanitized username against current server policy.
    private static func validateUsernameRules(_ username: String) throws {

        guard username.count >= minimumUsernameLength else { // Reject too-short usernames before any persistence work.
            throw Abort(.badRequest, reason: "Username must be at least \(minimumUsernameLength) characters.") // User-safe message guides correction.
        }

        guard username.count <= maximumUsernameLength else { // Reject overlong usernames even if sanitization somehow drifted.
            throw Abort(.badRequest, reason: "Username must be \(maximumUsernameLength) characters or fewer.") // User-safe message guides correction.
        }

        guard let firstCharacter = username.first else { // Defensive empty check protects against impossible state drift after sanitization.
            throw Abort(.badRequest, reason: "Username is required.") // Fail closed with a user-safe boundary message.
        }

        guard firstCharacter.isLetter else { // Require usernames to begin with a letter for readability and consistency.
            throw Abort(.badRequest, reason: "Username must start with a letter.") // User-safe rule explanation matches current client expectations.
        }

        let allowedPattern = #"^[a-z][a-z0-9_]{2,29}$"# // Practical server rule keeps username shape deterministic and aligned with client validation.
        let range = NSRange(location: 0, length: username.utf16.count) // NSRegularExpression uses UTF-16 ranges.
        guard let regex = try? NSRegularExpression(pattern: allowedPattern, options: []) else { // Regex creation failure should fail closed rather than silently accepting bad state.
            throw Abort(.internalServerError, reason: "Username validation configuration failed.") // Internal failure reflects server misconfiguration.
        }

        let match = regex.firstMatch(in: username, options: [], range: range) // Check the whole username against the allowed pattern.
        guard match != nil else { // Reject any username containing unsupported characters or invalid structure.
            throw Abort(.badRequest, reason: "Use only letters, numbers, and underscores.") // User-safe rule explanation matches current client expectations.
        }
    }
}