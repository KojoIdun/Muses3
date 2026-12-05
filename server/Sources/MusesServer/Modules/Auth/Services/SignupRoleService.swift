import Foundation
import Fluent
import Vapor

struct SignupRoleService {

    static func signupRole(
        request: SignupRoleRequestDTO,
        req: Request
    ) async throws -> SignupRoleResponseDTO {
        return try await req.db.transaction { db in
            let now = Date()

            let draft = try await SignupDraftAccess.requireActive(request.draftId, request: req, on: db)

            guard let current = SignupStep.from(draft.currentStep), current.hasReached(.role) else {
                throw Abort(.conflict, reason: "Draft is not ready for role.")
            }

            let sanitizedRole = sanitizeRole(request.role)
            guard sanitizedRole.isEmpty == false else {
                throw Abort(.badRequest, reason: "Please select a role.")
            }

            let encoded = try JSONEncoder().encode(sanitizedRole)
            guard let json = String(data: encoded, encoding: .utf8) else {
                throw Abort(.internalServerError, reason: "Failed to store role.")
            }

            draft.selectedRoleJSON = json
            draft.currentStep = SignupStep.signup_interests.rawValue
            draft.lastInteractedAt = now

            try await draft.save(on: db)

            return SignupRoleResponseDTO(
                draftId: request.draftId,
                role: sanitizedRole,
                nextStep: SignupStep.signup_interests.rawValue
            )
        }
    }

    private static func sanitizeRole(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return "" }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
            .lowercased(with: Locale(identifier: "en_US_POSIX"))
        let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: "_", options: .regularExpression)
        let bounded = String(collapsed.prefix(32))

        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789_")
        let sanitizedScalars = bounded.unicodeScalars.filter { allowed.contains($0) }
        let sanitized = String(String.UnicodeScalarView(sanitizedScalars))

        return sanitized
    }
}
