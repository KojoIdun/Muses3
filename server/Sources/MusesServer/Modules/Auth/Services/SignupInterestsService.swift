import Foundation
import Fluent
import Vapor

struct SignupInterestsService {

    static func signupInterests(
        request: SignupInterestsRequestDTO,
        req: Request
    ) async throws -> SignupInterestsResponseDTO {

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

        guard let current = SignupStep.from(draft.currentStep), current.hasReached(.signup_interests) else {
            throw Abort(.conflict, reason: "Draft is not ready for interests.")
        }

        let sanitized = sanitizeInterests(request.interests)

        guard sanitized.count <= AuthPolicy.Signup.maximumFashionInterests else {
            throw Abort(.badRequest, reason: "You can select up to 10 interests.")
        }

        let encoded = try JSONEncoder().encode(sanitized)
        guard let json = String(data: encoded, encoding: .utf8) else {
            throw Abort(.internalServerError, reason: "Failed to store interests.")
        }

        draft.fashionInterestsJSON = json
        draft.currentStep = SignupStep.profile_photo.rawValue
        draft.lastInteractedAt = now

        try await draft.save(on: db)

        return SignupInterestsResponseDTO(
            draftId: request.draftId,
            interests: sanitized,
            nextStep: SignupStep.profile_photo.rawValue
        )
    }

    private static func sanitizeInterests(_ rawInterests: [String]) -> [String] {
        var seen = Set<String>()
        var output: [String] = []

        for raw in rawInterests {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.isEmpty == false else { continue }

            let filteredScalars = trimmed.unicodeScalars.filter { scalar in
                CharacterSet.controlCharacters.contains(scalar) == false
            }

            let cleaned = String(String.UnicodeScalarView(filteredScalars))
            let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            let bounded = String(collapsed.prefix(64))
            guard bounded.isEmpty == false else { continue }

            let dedupeKey = bounded.lowercased(with: Locale(identifier: "en_US_POSIX"))
            guard seen.contains(dedupeKey) == false else { continue }

            seen.insert(dedupeKey)
            output.append(bounded)
        }

        return output
    }
}
