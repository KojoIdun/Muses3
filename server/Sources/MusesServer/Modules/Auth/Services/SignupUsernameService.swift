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
        return try await req.db.transaction { db in
            let now = Date() // Capture current time once so reservation-lifetime calculations remain internally consistent.

            let normalizedUsername = sanitizeUsername(request.username) // Normalize boundary input once so all later checks use the same canonical value.

            guard normalizedUsername.isEmpty == false else { // Reject empty username before any database work.
                throw Abort(.badRequest, reason: "Username is required.") // Boundary validation failure is a client error.
            }

            try validateUsernameRules(normalizedUsername) // Enforce server-authoritative username policy before any reservation work occurs.

            // MARK: - Load draft

            let draft = try await SignupDraftAccess.requireActive(request.draftId, request: req, on: db)

            guard draft.emailVerified || draft.phoneVerified,
                  let step = SignupStep.from(draft.currentStep),
                  step.hasReached(.username) else {
                throw Abort(.conflict, reason: "Verify your signup identifier before choosing a username.")
            }

            guard try await isAvailable(normalizedUsername, for: request.draftId, at: now, on: db) else {
                throw Abort(.conflict, reason: "Username is taken.")
            }

            // MARK: - Reserve username on current draft

            draft.username = normalizedUsername // Persist the normalized reserved username so later steps and final account promotion use server truth.
            draft.currentStep = "password" // Advance the draft because username reservation is now complete.
            draft.lastInteractedAt = now // Update interaction time so this reservation remains fresh and does not get released prematurely.

            try await draft.save(on: db) // Save reservation changes before responding so the username lock is authoritative.

            return SignupUsernameCheckResponseDTO(
                draftId: request.draftId, // Return the authoritative draft identity that now owns the username reservation.
                username: normalizedUsername, // Return the accepted username value the server actually reserved.
                normalizedUsername: normalizedUsername, // Return the canonical normalized form used for uniqueness and reservation logic.
                isAvailable: true, // True indicates the username is now reserved for this draft.
                nextStep: "password", // Password is the next expected step after successful username reservation.
                reservationExpiresAt: min(draft.expiresAt, now.addingTimeInterval(AuthPolicy.Signup.usernameReservationLifetime))
            )
        }
    }

    static func isAvailable(
        _ username: String, for draftID: UUID, at now: Date, on database: any Database
    ) async throws -> Bool {
        let user = try await User.query(on: database).filter(\.$username == username).first()
        guard user == nil else { return false }

        let reservationCutoff = now.addingTimeInterval(-AuthPolicy.Signup.usernameReservationLifetime)
        let reservation = try await SignupDraft.query(on: database)
            .filter(\.$username == username)
            .filter(\.$expiresAt > now)
            .filter(\.$status ~~ [.identifierVerified, .inProgress])
            .filter(\.$lastInteractedAt >= reservationCutoff)
            .filter(\.$id != draftID)
            .first()
        return reservation == nil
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

        return String(filtered.prefix(AuthPolicy.Signup.maximumUsernameLength)) // Cap to maximum length so oversized usernames are normalized safely before validation.
    }

    /// Validates the sanitized username against current server policy.
    private static func validateUsernameRules(_ username: String) throws {

        guard username.count >= AuthPolicy.Signup.minimumUsernameLength else { // Reject too-short usernames before any persistence work.
            throw Abort(.badRequest, reason: "Username must be at least \(AuthPolicy.Signup.minimumUsernameLength) characters.") // User-safe message guides correction.
        }

        guard username.count <= AuthPolicy.Signup.maximumUsernameLength else { // Reject overlong usernames even if sanitization somehow drifted.
            throw Abort(.badRequest, reason: "Username must be \(AuthPolicy.Signup.maximumUsernameLength) characters or fewer.") // User-safe message guides correction.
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
