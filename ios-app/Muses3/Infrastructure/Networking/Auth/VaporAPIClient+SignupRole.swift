import Foundation // Needed for DTO transport and string sanitization helpers.

extension VaporAPIClient { // Extend existing concrete client so call sites remain unchanged.

    // MARK: - Signup Role

    func submitSignupRole(
        _ request: SignupRoleRequestDTO
    ) async throws -> SignupRoleResponseDTO {

        let sanitizedRole = sanitizeRole(request.role)
        guard sanitizedRole.isEmpty == false else {
            throw APIClientError.invalidInput(reason: "Please select a role.")
        }

        let requestBody = SignupRoleRequestDTO(
            draftId: request.draftId,
            role: sanitizedRole
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "role"],
            method: "POST",
            body: requestBody,
            requiresAuthorization: false,
            signupDraftID: requestBody.draftId,
            responseType: SignupRoleResponseDTO.self,
            decodingFailureReason: "Unexpected response format from /auth/signup/role."
        )
    }

    // MARK: - Helpers

    private func sanitizeRole(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return "" }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
        let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let bounded = String(collapsed.prefix(AuthInputPolicy.Role.maximumLength))
        return bounded
    }
}
