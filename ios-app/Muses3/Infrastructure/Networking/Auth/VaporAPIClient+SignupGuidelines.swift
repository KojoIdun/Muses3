import Foundation

extension VaporAPIClient {

    func acceptSignupGuidelines(
        _ request: SignupGuidelinesAcceptRequestDTO
    ) async throws -> SignupGuidelinesAcceptResponseDTO {

        let trimmedVersion = request.guidelinesVersion
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let requestBody = SignupGuidelinesAcceptRequestDTO(
            draftId: request.draftId,
            hasAcceptedTCPP: request.hasAcceptedTCPP,
            guidelinesVersion: trimmedVersion.isEmpty ? "v1" : String(trimmedVersion.prefix(40))
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "guidelines", "accept"],
            method: "POST",
            body: requestBody,
            requiresAuthorization: false,
            signupDraftID: requestBody.draftId,
            responseType: SignupGuidelinesAcceptResponseDTO.self,
            decodingFailureReason: "Unexpected response format from /auth/signup/guidelines/accept."
        )
    }
}
