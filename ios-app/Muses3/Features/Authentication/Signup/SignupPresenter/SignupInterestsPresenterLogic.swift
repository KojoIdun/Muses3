import Foundation

extension SignupPresenter {

    var canContinueFromSignupInterests: Bool {
        guard flow.draftId != nil else { return false }
        guard flow.fashionInterests.count <= 10 else { return false }
        return isLoading == false
    }

    func toggleSignupInterest(_ tag: String) {
        errorMessage = nil

        if flow.fashionInterests.contains(tag) {
            flow.fashionInterests.removeAll { $0 == tag }
            return
        }

        guard flow.fashionInterests.count < 10 else {
            errorMessage = "You can select up to 10 interests."
            return
        }

        flow.fashionInterests.append(tag)
    }

    func submitSignupInterestsStep() async {
        errorMessage = nil

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let response = try await interactor.submitSignupInterests(
                draftId: draftId,
                interests: flow.fashionInterests
            )

            flow.fashionInterests = response.interests
            moveToStep(named: response.nextStep)
        } catch {
            errorMessage = map(error: error)
        }
    }
}
