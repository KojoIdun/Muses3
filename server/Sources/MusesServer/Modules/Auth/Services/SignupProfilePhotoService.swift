import Foundation // Needed for Date, Locale, CharacterSet, and scalar/string sanitization helpers.
import Fluent // Needed for draft persistence work.
import Vapor // Needed for request/db access and Abort errors.

/// Service handling the signup profile-photo step.
struct SignupProfilePhotoService {

    /// Stores profile-photo step state on an existing signup draft and advances to guidelines.
    static func signupProfilePhoto(
        request: SignupProfilePhotoRequestDTO,
        req: Request
    ) async throws -> SignupProfilePhotoResponseDTO {

        let db = req.db
        let now = Date()

        guard let draft = try await SignupDraft.find(request.draftId, on: db) else {
            throw Abort(.notFound, reason: "Signup draft not found.")
        }

        guard draft.status != .expired else {
            throw Abort(.gone, reason: "Signup draft has expired.")
        }

        guard draft.status != .completed else {
            throw Abort(.conflict, reason: "Signup draft is already completed.")
        }

        guard let current = SignupStep.from(draft.currentStep), current.hasReached(.profile_photo) else {
            throw Abort(.conflict, reason: "Draft is not ready for profile photo.")
        }

        let sanitizedUploadKey = sanitizeUploadKey(request.profilePhotoUploadKey)

        if request.hasProfilePhoto {
            guard sanitizedUploadKey != nil else {
                throw Abort(.badRequest, reason: "Profile photo upload key is required when continuing with a profile photo.")
            }
            draft.profilePhotoUploadKey = sanitizedUploadKey
        } else {
            draft.profilePhotoUploadKey = nil
        }

        draft.currentStep = SignupStep.guidelines.rawValue
        draft.lastInteractedAt = now

        try await draft.save(on: db)

        return SignupProfilePhotoResponseDTO(
            draftId: request.draftId,
            profilePhotoUploadKey: draft.profilePhotoUploadKey,
            hasProfilePhoto: draft.profilePhotoUploadKey != nil,
            nextStep: SignupStep.guidelines.rawValue
        )
    }

    /// Sanitizes an optional upload key.
    private static func sanitizeUploadKey(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
        let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let bounded = String(collapsed.prefix(256))
        return bounded.isEmpty ? nil : bounded
    }
}
