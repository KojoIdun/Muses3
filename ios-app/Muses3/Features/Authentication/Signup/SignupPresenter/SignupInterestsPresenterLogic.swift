import Foundation

extension SignupPresenter {

    var canContinueFromSignupInterests: Bool {
        guard flow.draftId != nil else { return false }
        guard flow.fashionInterests.count >= 1 else { return false }
        guard flow.fashionInterests.count <= 10 else { return false }
        return isLoading == false
    }

    func toggleSignupInterest(_ tag: String) {
        errorMessage = nil

        if flow.fashionInterests.contains(tag) {
            flow.fashionInterests.removeAll { $0 == tag }
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "interests", from: "selected", to: "deselected", metadata: signupPresenterMetadata(screen: "interests", draftID: flow.draftId, extra: ["operation": "toggle_interest", "tag": tag, "interest_count": String(flow.fashionInterests.count)]))
            return
        }

        guard flow.fashionInterests.count < 10 else {
            errorMessage = "You can select up to 10 interests."
            trackSignupValidationFailure("interests", reason: "max_count_exceeded", screen: "interests", draftID: flow.draftId, extra: ["operation": "toggle_interest", "interest_count": String(flow.fashionInterests.count)])
            return
        }

        flow.fashionInterests.append(tag)
        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "interests", from: "deselected", to: "selected", metadata: signupPresenterMetadata(screen: "interests", draftID: flow.draftId, extra: ["operation": "toggle_interest", "tag": tag, "interest_count": String(flow.fashionInterests.count)]))
    }

    func submitSignupInterestsStep() async {
        errorMessage = nil
        trackSignupCTA("continue", screen: "interests", draftID: flow.draftId, extra: ["operation": "signup_interests", "interest_count": String(flow.fashionInterests.count)])

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            trackSignupUserVisibleError("draft_missing", screen: "interests", extra: ["operation": "signup_interests"])
            return
        }

        setLoading(true)
        defer { setLoading(false) }

        do {
            let response = try await interactor.submitSignupInterests(
                draftId: draftId,
                interests: flow.fashionInterests
            )

            flow.fashionInterests = response.interests
            moveToStep(named: response.nextStep)
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "interests", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "interests", draftID: draftId, extra: ["operation": "signup_interests", "next_step": response.nextStep, "interest_count": String(response.interests.count)]))
        } catch {
            errorMessage = map(error: error)
            trackSignupUserVisibleError("signup_interests_failed", screen: "interests", draftID: draftId, extra: ["operation": "signup_interests", "interest_count": String(flow.fashionInterests.count)])
        }
    }
}
