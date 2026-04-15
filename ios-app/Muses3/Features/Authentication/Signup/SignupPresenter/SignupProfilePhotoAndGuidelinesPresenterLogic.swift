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
        trackSignupCTA("skip_profile_photo", screen: "profilePhoto", draftID: flow.draftId, extra: ["operation": "signup_profile_photo"])
        await submitSignupProfilePhotoStep(hasProfilePhoto: false)
    }

    /// Submits selected profile-photo state (`Continue`) and advances to guidelines.
    func continueSignupProfilePhotoStep() async {
        trackSignupCTA("continue", screen: "profilePhoto", draftID: flow.draftId, extra: ["operation": "signup_profile_photo"])
        await submitSignupProfilePhotoStep(hasProfilePhoto: true)
    }

    private func submitSignupProfilePhotoStep(hasProfilePhoto: Bool) async {
        errorMessage = nil

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            trackSignupUserVisibleError("draft_missing", screen: "profilePhoto", extra: ["operation": "signup_profile_photo"])
            return
        }

        if hasProfilePhoto {
            guard flow.profilePhotoUploadKey?.isEmpty == false else {
                errorMessage = "Please upload a profile photo or tap Not now."
                trackSignupValidationFailure("profile_photo", reason: "missing_upload", screen: "profilePhoto", draftID: draftId, extra: ["operation": "signup_profile_photo"])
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
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "profilePhoto", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "profilePhoto", draftID: draftId, extra: ["operation": "signup_profile_photo", "next_step": response.nextStep, "has_profile_photo": String(hasProfilePhoto)]))
        } catch {
            errorMessage = map(error: error)
            trackSignupUserVisibleError("signup_profile_photo_failed", screen: "profilePhoto", draftID: draftId, extra: ["operation": "signup_profile_photo"])
        }
    }

    /// Submits guidelines acceptance and finalizes signup draft.
    func acceptSignupGuidelinesStep() async {
        errorMessage = nil
        trackSignupCTA("accept_guidelines", screen: "guidelines", draftID: flow.draftId, extra: ["operation": "signup_guidelines_accept"])

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            trackSignupUserVisibleError("draft_missing", screen: "guidelines", extra: ["operation": "signup_guidelines_accept"])
            return
        }

        guard flow.hasAcceptedTCPP else {
            errorMessage = "You must accept terms and privacy policy before continuing."
            trackSignupValidationFailure("guidelines", reason: "required", screen: "guidelines", draftID: draftId, extra: ["operation": "signup_guidelines_accept"])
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

            telemetry.signupCompleted(response: response)
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "guidelines", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "guidelines", draftID: draftId, extra: ["operation": "signup_guidelines_accept", "next_step": response.nextStep]))

            // When the server returns a token, start an authenticated session immediately so
            // AppCoordinator routes straight to the home feed without a separate login step.
            if response.nextStep == "completed",
               let accessToken = response.accessToken,
               let expiresAt = response.accessTokenExpiresAt {
                resetForFreshSignupStart()
                onSignupCompleted?(
                    UserID(response.userId),
                    accessToken,
                    expiresAt,
                    response.refreshToken,
                    response.refreshTokenExpiresAt
                )
            } else {
                moveToStep(named: response.nextStep)
            }
        } catch {
            errorMessage = map(error: error)
            trackSignupUserVisibleError("signup_guidelines_accept_failed", screen: "guidelines", draftID: draftId, extra: ["operation": "signup_guidelines_accept"])
        }
    }
}
