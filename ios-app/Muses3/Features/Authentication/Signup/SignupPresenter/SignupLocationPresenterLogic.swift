import Foundation // Needed for async submit flow and state updates for location step.

extension SignupPresenter { // Extend existing presenter so location step follows established per-step file pattern.

    var canSkipLocation: Bool { // Skip button should disable only while any submit workflow is in flight.
        isLoading == false && isRequestingLocationPermission == false
    }

    var canAllowLocation: Bool { // Allow button should disable while submit or permission flow is running.
        isLoading == false && isRequestingLocationPermission == false
    }

    func skipLocationStep() async { // User chose not to share location.
        trackSignupCTA("skip_location", screen: "location", draftID: flow.draftId, extra: ["operation": "signup_location"])
        await submitLocation(
            locationPermissionGranted: false,
            countryCode: nil,
            regionCode: nil,
            city: nil
        )
    }

    func allowLocationStep() async { // User chose to allow location and trigger iOS permission prompt.
        errorMessage = nil // Clear stale errors before starting permission flow.
        trackSignupCTA("allow_location", screen: "location", draftID: flow.draftId, extra: ["operation": "signup_location_permission"])
        isRequestingLocationPermission = true // Blocks duplicate taps and informs UI while prompt/lookup runs.

        let permissionResult = await locationPermissionClient.requestPermissionAndResolveLocation() // Request iPhone permission and best-effort coarse location.

        isRequestingLocationPermission = false // Permission flow completed, so interaction can resume.

        switch permissionResult {
        case .denied:
            errorMessage = "Location access is currently denied for Muses. Enable it in iPhone Settings, or tap Not now to continue without location."
            trackSignupUserVisibleError("location_permission_denied", screen: "location", draftID: flow.draftId, extra: ["operation": "signup_location_permission"])

        case .servicesDisabled:
            errorMessage = "Location Services are turned off on this device. Turn them on in Settings, or tap Not now to continue without location."
            trackSignupUserVisibleError("location_services_disabled", screen: "location", draftID: flow.draftId, extra: ["operation": "signup_location_permission"])

        case .authorized(let location):
            await submitLocation(
                locationPermissionGranted: true,
                countryCode: location?.countryCode,
                regionCode: location?.regionCode,
                city: location?.city
            )
        }
    }

    private func submitLocation(
        locationPermissionGranted: Bool,
        countryCode: String?,
        regionCode: String?,
        city: String?
    ) async {

        errorMessage = nil // Clear stale screen-level errors before submit begins.
        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "location", from: "idle", to: "submitting", metadata: signupPresenterMetadata(screen: "location", draftID: flow.draftId, extra: ["operation": "signup_location", "location_permission_granted": String(locationPermissionGranted)]))

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            trackSignupUserVisibleError("draft_missing", screen: "location", extra: ["operation": "signup_location"])
            return
        }

        isLoading = true // Prevent duplicate submissions while request is in flight.
        defer { isLoading = false } // Always clear loading when request finishes.

        do {
            let response = try await interactor.submitSignupLocation(
                draftId: draftId,
                locationPermissionGranted: locationPermissionGranted,
                countryCode: countryCode,
                regionCode: regionCode,
                city: city
            )

            flow.locationPermissionGranted = response.locationPermissionGranted
            flow.locationCountryCode = response.countryCode
            flow.locationRegionCode = response.regionCode
            flow.locationCity = response.city

            moveToStep(named: response.nextStep)
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "location", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "location", draftID: draftId, extra: ["operation": "signup_location", "next_step": response.nextStep]))
        } catch {
            errorMessage = map(error: error)
            trackSignupUserVisibleError("signup_location_failed", screen: "location", draftID: draftId, extra: ["operation": "signup_location"])
        }
    }
}
