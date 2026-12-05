import Foundation

extension VaporAPIClient {

    func submitSignupInterests(
        _ request: SignupInterestsRequestDTO
    ) async throws -> SignupInterestsResponseDTO {

        let boundedInterests = Array(request.interests.prefix(10))

        let requestBody = SignupInterestsRequestDTO(
            draftId: request.draftId,
            interests: boundedInterests
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "interests"],
            method: "POST",
            body: requestBody,
            requiresAuthorization: false,
            signupDraftID: requestBody.draftId,
            responseType: SignupInterestsResponseDTO.self,
            decodingFailureReason: "Unexpected response format from /auth/signup/interests."
        )
    }
}
