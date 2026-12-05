import Fluent
import Vapor

struct SignupDraftResumeRequest: Content {
    let draftId: UUID
}

struct SignupDraftResumeResponse: Content {
    let outcome: String
    var currentStep: String? = nil
    var expiresAt: Date? = nil
    var method: String? = nil
    var destination: String? = nil
    var birthday: Date? = nil
    var username: String? = nil
    var displayName: String? = nil
    var verificationExpiresAt: Date? = nil
    var resendAvailableAt: Date? = nil
}

enum SignupDraftResume {
    static func status(request: Request) async throws -> SignupDraftResumeResponse {
        let input = try request.content.decode(SignupDraftResumeRequest.self)
        return try await request.db.transaction { database in
            guard let draft = try await SignupDraftAccess.load(input.draftId, on: database, lock: true),
                  SignupDraftAccess.matches(
                    request.headers.first(name: SignupDraftAccess.credentialHeader), draft: draft
                  ) else {
                return SignupDraftResumeResponse(outcome: "missing")
            }

            if draft.status == .completed {
                let cutoff = Date().addingTimeInterval(-SignupDraftCleanupJob.completedRetention)
                return SignupDraftResumeResponse(outcome: draft.lastInteractedAt > cutoff ? "completed" : "missing")
            }
            if draft.status == .cancelled {
                return SignupDraftResumeResponse(outcome: "cancelled")
            }
            guard SignupDraftAccess.isActive(draft, at: Date()) else {
                return SignupDraftResumeResponse(outcome: "expired")
            }
            guard var step = SignupStep.from(draft.currentStep) else {
                throw Abort(.internalServerError, reason: "Signup draft step is invalid.")
            }
            if step.hasReached(.password), let username = draft.username,
               try await SignupUsernameService.isAvailable(username, for: input.draftId, at: Date(), on: database) == false {
                draft.username = nil
                draft.usernameNormalized = nil
                draft.currentStep = SignupStep.username.rawValue
                try await draft.save(on: database)
                step = .username
            }
            let challenge: SignupVerificationChallenge?
            if step == .verify_identifier, let method = draft.signupMethod {
                let channel: SignupVerificationChallengeType = method == .email ? .email : .phone
                challenge = try await SignupVerificationChallenge.query(on: database)
                    .filter(\.$signupDraft.$id == input.draftId)
                    .filter(\.$type == channel)
                    .filter(\.$verifiedAt == nil)
                    .sort(\.$createdAt, .descending)
                    .first()
            } else {
                challenge = nil
            }
            return SignupDraftResumeResponse(
                outcome: "active",
                currentStep: step.rawValue,
                expiresAt: draft.expiresAt,
                method: draft.signupMethod?.rawValue,
                destination: draft.email ?? draft.phone,
                birthday: draft.birthday,
                username: draft.username,
                displayName: draft.displayName,
                verificationExpiresAt: challenge?.expiresAt,
                resendAvailableAt: challenge?.resendAfter
            )
        }
    }
}
