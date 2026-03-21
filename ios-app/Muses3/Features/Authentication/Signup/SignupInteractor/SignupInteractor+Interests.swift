import Foundation

extension SignupInteractor {

    func submitSignupInterests(
        draftId: UUID,
        interests: [String]
    ) async throws -> SignupInterestsResponseDTO {
        telemetry.signupDraftOperationStarted(operation: "signup_interests", draftID: draftId, metadata: ["interest_count": String(interests.count)])

        let request = SignupInterestsRequestDTO(
            draftId: draftId,
            interests: Array(interests.prefix(10))
        )

        do {
            let response = try await apiClient.submitSignupInterests(request)
            telemetry.signupDraftOperationSucceeded(
                operation: "signup_interests",
                draftID: draftId,
                metadata: [
                    "interest_count": String(response.interests.count),
                    "interests": response.interests.joined(separator: ","),
                    "next_step": response.nextStep
                ]
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_interests", draftID: draftId, reason: "request_failed")
            throw error
        }
    }
}
