import Foundation

struct SignupDraftResumeResponse: Decodable {
    enum Outcome: String, Decodable {
        case active, expired, cancelled, missing, completed
    }

    let outcome: Outcome
    let currentStep: String?
    let expiresAt: Date?
    let method: String?
    let destination: String?
    let birthday: Date?
    let username: String?
    let displayName: String?
    let verificationExpiresAt: Date?
    let resendAvailableAt: Date?
}

private struct SignupDraftResumeRequest: Encodable {
    let draftId: UUID
}

extension VaporAPIClient {
    func resumeSignupDraft(_ draftId: UUID) async throws -> SignupDraftResumeResponse {
        try await sendJSONRequest(
            pathComponents: ["auth", "signup", "resume"],
            method: "POST",
            body: SignupDraftResumeRequest(draftId: draftId),
            requiresAuthorization: false,
            signupDraftID: draftId,
            responseType: SignupDraftResumeResponse.self,
            decodingFailureReason: "Unexpected signup resume response."
        )
    }
}
