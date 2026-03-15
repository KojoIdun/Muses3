import Foundation

extension SignupInteractor {

    func submitSignupInterests(
        draftId: UUID,
        interests: [String]
    ) async throws -> SignupInterestsResponseDTO {

        let request = SignupInterestsRequestDTO(
            draftId: draftId,
            interests: Array(interests.prefix(10))
        )

        return try await apiClient.submitSignupInterests(request)
    }
}
