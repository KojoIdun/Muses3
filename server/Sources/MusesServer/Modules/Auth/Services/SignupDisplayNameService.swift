import Foundation // Needed for Date, Locale, CharacterSet, and string handling used by display-name sanitization and validation.
import Fluent // Needed for Fluent queries and persistence of SignupDraft during display-name attachment.
import Vapor // Needed for Request and Abort so the service can enforce business rules with HTTP-safe failures.

/// Service responsible only for signup display-name validation and persistence.
///
/// This service owns:
/// - server-authoritative display-name sanitization
/// - server-authoritative display-name validation
/// - attaching displayName to the signup draft
/// - advancing the draft to the location step
///
/// It intentionally does not own:
/// - login
/// - signup draft creation
/// - username reservation
/// - password persistence
/// - later onboarding steps
struct SignupDisplayNameService { // Stateless namespace-style service is appropriate because all work is request-scoped.

    // MARK: - Signup Display Name

    /// Validates and stores a display name for an in-progress signup draft.
    ///
    /// Behavior:
    /// - sanitizes raw boundary display-name input
    /// - validates the sanitized display name against current server policy
    /// - stores displayName on the signup draft
    /// - advances the draft to the location step
    static func signupDisplayName( // Main display-name slice entry point for backend signup continuation.
        request: SignupDisplayNameRequestDTO, // Typed DTO decoded by the controller so boundary input is explicit and testable.
        req: Request // Request is needed for request-scoped database access.
    ) async throws -> SignupDisplayNameResponseDTO { // Returns the accepted display name and next-step metadata for the client.

        let db = req.db // Capture the request-scoped database handle once so all persistence work stays in one request context.
        let now = Date() // Capture current time once so draft activity timestamps remain internally consistent.

        let sanitizedDisplayName = sanitizeDisplayName(request.displayName) // Normalize untrusted boundary input once so all later checks use the same safe value.

        try validateDisplayName(sanitizedDisplayName) // Enforce server-authoritative display-name rules before any persistence happens.

        guard let draft = try await SignupDraft.find(request.draftId, on: db) else { // Display-name attachment is draft-bound, so the draft must exist.
            throw Abort(.notFound, reason: "Signup draft not found.") // Not found reflects a missing or invalid draft reference cleanly.
        }

        guard draft.status != .expired else { // Expired drafts must not continue accepting profile data.
            throw Abort(.gone, reason: "Signup draft has expired.") // Gone accurately reflects a once-valid resource that is no longer usable.
        }

        guard draft.status != .completed else { // Completed drafts should not re-enter the display-name step.
            throw Abort(.conflict, reason: "Signup draft is already completed.") // Conflict prevents mutating a finished draft improperly.
        }

        guard draft.passwordHash != nil else { // Display-name should only be accepted after password has already been attached successfully.
            throw Abort(.conflict, reason: "Password step must be completed first.") // Conflict keeps step order deterministic and server-authoritative.
        }

        guard let current = SignupStep.from(draft.currentStep), 
        current.hasReached(.display_name) else {
            throw Abort(.conflict, reason: "Draft is not ready for display name.")
        }

        draft.displayName = sanitizedDisplayName // Persist the accepted visible display name exactly as the server approved it.
        draft.currentStep = "location" // Advance the draft because display-name step is now complete and location is next in the flow.
        draft.lastInteractedAt = now // Refresh activity timestamp so the draft remains active after successful submission.

        try await draft.save(on: db) // Save all changes before returning success so next-step progression is authoritative.

        return SignupDisplayNameResponseDTO( // Return the accepted server truth so the client stays aligned with persistence.
            draftId: request.draftId, // Echo the authoritative draft identity already being carried by the client.
            displayName: sanitizedDisplayName, // Return the exact display name accepted by server validation and sanitization.
            nextStep: "location" // Tell the client the next expected screen after successful display-name submission.
        )
    }

    // MARK: - Display Name Helpers

    /// Sanitizes display-name input at the service boundary.
    private static func sanitizeDisplayName(_ raw: String) -> String { // Centralized boundary sanitization keeps all callers aligned.

        let trimmed = raw // Begin with raw boundary input because every inbound character must be treated as untrusted.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so copied values behave predictably.

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in // Scalar-level filtering prevents invisible control characters from entering persistence.
            CharacterSet.controlCharacters.contains(scalar) == false && CharacterSet(charactersIn: "\u{200B}\u{200C}\u{200D}\u{FEFF}").contains(scalar) == false // Strip control and common zero-width characters to avoid spoofing and hard-to-debug rendering issues.
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars)) // Rebuild the visible string after removing disallowed scalars.
        let collapsedWhitespace = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression) // Collapse repeated internal whitespace so storage remains consistent and readable.

        return String(collapsedWhitespace.prefix(AuthPolicy.Signup.maximumDisplayNameLength)) // Hard-cap the value so oversized payloads cannot persist beyond current policy.
    }

    /// Validates the sanitized display name against current server policy.
    private static func validateDisplayName(_ displayName: String) throws { // Server remains the final authority even if the client validates locally.

        guard displayName.isEmpty == false else { // Empty display names must fail immediately before any persistence work.
            throw Abort(.badRequest, reason: "Display name is required.") // User-safe boundary failure keeps correction straightforward.
        }

        guard displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { // All-whitespace visible names must still fail even after sanitation.
            throw Abort(.badRequest, reason: "Display name is required.") // User-safe boundary failure keeps correction straightforward.
        }

        guard displayName.count >= AuthPolicy.Signup.minimumDisplayNameLength else { // Defensive lower-bound guard keeps policy explicit even though current sanitation already enforces visible content.
            throw Abort(.badRequest, reason: "Display name is required.") // User-safe message keeps the correction simple and predictable.
        }

        guard displayName.count <= AuthPolicy.Signup.maximumDisplayNameLength else { // Defensive upper-bound guard protects against future sanitation drift.
            throw Abort(.badRequest, reason: "Display name must be \(AuthPolicy.Signup.maximumDisplayNameLength) characters or fewer.") // User-safe maximum-length message keeps client/server expectations aligned.
        }

        guard displayNameContainsOnlyAllowedCharacters(displayName) else { // Special characters must be rejected to keep display names safe and readable.
            throw Abort(.badRequest, reason: "Display name can only contain letters, numbers, spaces, and basic punctuation.") // User-safe message clarifies which characters are allowed.
        }
    }

    /// Checks if the display name contains only allowed characters.
    private static func displayNameContainsOnlyAllowedCharacters(_ displayName: String) -> Bool {
        let allowedCharacterSet = CharacterSet.letters.union(CharacterSet.decimalDigits).union(CharacterSet(charactersIn: AuthPolicy.Signup.displayNameAllowedCharacters))
        let displayNameCharacterSet = CharacterSet(charactersIn: displayName)
        return displayNameCharacterSet.isSubset(of: allowedCharacterSet)
    }
}
