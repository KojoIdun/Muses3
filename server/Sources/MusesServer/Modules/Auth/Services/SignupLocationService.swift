import Foundation // Needed for Date, Locale, CharacterSet, and string sanitization helpers.
import Fluent // Needed for loading and updating SignupDraft.
import Vapor // Needed for Request and Abort.

/// Service responsible only for signup location permission + optional coarse-location persistence.
struct SignupLocationService { // Stateless namespace-style service keeps request scope explicit and testable.

    /// Maximum stored length for coarse location fields.
    private static let maximumLocationFieldLength = 80 // Conservative bound keeps storage and moderation predictable.

    /// Validates and stores location-step data for an in-progress signup draft.
    static func signupLocation(
        request: SignupLocationRequestDTO,
        req: Request
    ) async throws -> SignupLocationResponseDTO {

        let db = req.db // Capture request-scoped DB handle once for consistency.
        let now = Date() // Capture one consistent interaction timestamp.

        guard let draft = try await SignupDraft.find(request.draftId, on: db) else {
            throw Abort(.notFound, reason: "Signup draft not found.")
        }

        guard draft.status != .expired else {
            throw Abort(.gone, reason: "Signup draft has expired.")
        }

        guard draft.status != .completed else {
            throw Abort(.conflict, reason: "Signup draft is already completed.")
        }

        guard let current = SignupStep.from(draft.currentStep), current.hasReached(.location) else {
            throw Abort(.conflict, reason: "Draft is not ready for location.")
        }

        let granted = request.locationPermissionGranted // Keep one canonical bool value for this request.

        draft.locationPermissionGranted = granted // Persist explicit permission choice.

        if granted { // Persist coarse location only when user explicitly allowed location usage.
            draft.locationCountryCode = sanitizeCountryCode(request.countryCode)
            draft.locationRegionCode = sanitizeLocationText(request.regionCode)
            draft.locationCity = sanitizeLocationText(request.city)
        } else { // Denied/skip path must clear any previously persisted location details for deterministic state.
            draft.locationCountryCode = nil
            draft.locationRegionCode = nil
            draft.locationCity = nil
        }

        draft.currentStep = "role" // Role is the next step after location in the canonical signup pipeline.
        draft.lastInteractedAt = now // Refresh activity timestamp after successful location-step submission.

        try await draft.save(on: db)

        return SignupLocationResponseDTO(
            draftId: request.draftId,
            locationPermissionGranted: draft.locationPermissionGranted,
            countryCode: draft.locationCountryCode,
            regionCode: draft.locationRegionCode,
            city: draft.locationCity,
            nextStep: "role"
        )
    }

    /// Sanitizes optional country code into uppercase ISO-like shape.
    private static func sanitizeCountryCode(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let lettersOnly = trimmed.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        let normalized = String(String.UnicodeScalarView(lettersOnly))
            .uppercased(with: Locale(identifier: "en_US_POSIX"))

        guard normalized.isEmpty == false else { return nil }
        return String(normalized.prefix(3)) // Supports ISO-2 and defensive ISO-3-like values.
    }

    /// Sanitizes optional region/city text.
    private static func sanitizeLocationText(_ raw: String?) -> String? {
        guard let raw else { return nil }

        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
        let collapsedWhitespace = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let bounded = String(collapsedWhitespace.prefix(maximumLocationFieldLength))

        return bounded.isEmpty ? nil : bounded
    }
}
