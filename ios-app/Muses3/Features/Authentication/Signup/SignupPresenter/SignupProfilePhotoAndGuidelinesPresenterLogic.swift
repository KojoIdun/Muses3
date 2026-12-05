import Foundation

extension SignupPresenter {

    /// Continue button on profile-photo screen should only enable when a photo has been selected
    /// (selectedProfilePhoto is set) or previously uploaded (profilePhotoUploadKey is set).
    ///
    /// selectedProfilePhoto is set the moment the user saves their crop — before any upload.
    /// profilePhotoUploadKey is set only after a successful S3 upload. Checking both covers
    /// the retry case: if the first Continue attempt fails mid-upload, the image is still in
    /// selectedProfilePhoto and the button stays enabled for a retry.
    var canContinueFromProfilePhoto: Bool {
        guard flow.draftId != nil else { return false }
        guard isLoading == false else { return false }
        return flow.selectedProfilePhoto != nil || flow.profilePhotoUploadKey != nil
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

        setLoading(true)
        defer { setLoading(false) }

        do {
            if hasProfilePhoto {
                // If the photo hasn't been uploaded yet (first attempt or after a failure),
                // upload it now. If it was already uploaded on a previous attempt, skip the
                // upload and reuse the existing key.
                if flow.profilePhotoUploadKey == nil {
                    guard let image = flow.selectedProfilePhoto else {
                        errorMessage = "Please select a profile photo or tap Not now."
                        trackSignupValidationFailure("profile_photo", reason: "missing_image", screen: "profilePhoto", draftID: draftId, extra: ["operation": "signup_profile_photo"])
                        return
                    }

                    // uploadAndRegisterProfilePhoto:
                    //   1. Calls POST /media/presigned-upload to get a signed S3 PUT URL + key.
                    //   2. PUTs the image bytes directly to S3 via MediaUploadService.
                    //   3. Calls POST /auth/signup/profile-photo with the S3 key.
                    let response = try await interactor.uploadAndRegisterProfilePhoto(
                        draftId: draftId,
                        image: image
                    )

                    // Store the S3 key so retries skip the upload step.
                    flow.profilePhotoUploadKey = response.profilePhotoUploadKey
                    // Clear the in-memory image now that the upload succeeded.
                    flow.selectedProfilePhoto = nil

                    moveToStep(named: response.nextStep)
                    telemetry.presenterStateTransitionChanged(flow: "signup", screen: "profilePhoto", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "profilePhoto", draftID: draftId, extra: ["operation": "signup_profile_photo", "next_step": response.nextStep, "has_profile_photo": "true"]))
                } else {
                    // Photo was already uploaded on a previous attempt — just submit the key.
                    let response = try await interactor.submitSignupProfilePhoto(
                        draftId: draftId,
                        hasProfilePhoto: true,
                        profilePhotoUploadKey: flow.profilePhotoUploadKey
                    )
                    flow.profilePhotoUploadKey = response.profilePhotoUploadKey
                    moveToStep(named: response.nextStep)
                    telemetry.presenterStateTransitionChanged(flow: "signup", screen: "profilePhoto", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "profilePhoto", draftID: draftId, extra: ["operation": "signup_profile_photo", "next_step": response.nextStep, "has_profile_photo": "true"]))
                }
            } else {
                // Skip path — no photo selected.
                let response = try await interactor.submitSignupProfilePhoto(
                    draftId: draftId,
                    hasProfilePhoto: false,
                    profilePhotoUploadKey: nil
                )
                flow.profilePhotoUploadKey = response.profilePhotoUploadKey
                moveToStep(named: response.nextStep)
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "profilePhoto", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "profilePhoto", draftID: draftId, extra: ["operation": "signup_profile_photo", "next_step": response.nextStep, "has_profile_photo": "false"]))
            }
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

        setLoading(true)
        defer { setLoading(false) }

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
            setLoading(false)
            await restoreSignupDraft()
        }
    }
}
