import Foundation

extension SignupPresenter {

    /// Continue button on profile-photo screen should only enable when a photo key exists and no request is in flight.
    var canContinueFromProfilePhoto: Bool {
        guard flow.draftId != nil else { return false }
        guard isLoading == false else { return false }
        guard flow.profilePhotoUploadKey?.isEmpty == false else { return false }
        return true
    }

    /// Accept button on guidelines screen should only enable once legal checkbox is checked and no request is in flight.
    var canAcceptGuidelines: Bool {
        guard flow.draftId != nil else { return false }
        guard isLoading == false else { return false }
        return flow.hasAcceptedTCPP
    }

    /// Submits explicit profile-photo skip state (`Not now`) and advances to guidelines.
    func skipSignupProfilePhotoStep() async {
        await submitSignupProfilePhotoStep(hasProfilePhoto: false)
    }

    /// Submits selected profile-photo state (`Continue`) and advances to guidelines.
    func continueSignupProfilePhotoStep() async {
        await submitSignupProfilePhotoStep(hasProfilePhoto: true)
    }

    private func submitSignupProfilePhotoStep(hasProfilePhoto: Bool) async {
        errorMessage = nil

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            return
        }

        if hasProfilePhoto {
            guard flow.profilePhotoUploadKey?.isEmpty == false else {
                errorMessage = "Please upload a profile photo or tap Not now."
                return
            }
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let response = try await interactor.submitSignupProfilePhoto(
                draftId: draftId,
                hasProfilePhoto: hasProfilePhoto,
                profilePhotoUploadKey: flow.profilePhotoUploadKey
            )

            flow.profilePhotoUploadKey = response.profilePhotoUploadKey
            moveToStep(named: response.nextStep)
        } catch {
            errorMessage = map(error: error)
        }
    }

    /// Submits guidelines acceptance and finalizes signup draft.
    func acceptSignupGuidelinesStep() async {
        errorMessage = nil

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            return
        }

        guard flow.hasAcceptedTCPP else {
            errorMessage = "You must accept terms and privacy policy before continuing."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let response = try await interactor.acceptSignupGuidelines(
                draftId: draftId,
                hasAcceptedTCPP: flow.hasAcceptedTCPP,
                guidelinesVersion: "v1"
            )

            telemetry.signupCompleted(
                draftID: response.draftId,
                userID: response.userId,
                guidelinesVersion: response.guidelinesVersionAccepted
            )
            moveToStep(named: response.nextStep)
        } catch {
            errorMessage = map(error: error)
        }
    }
}
