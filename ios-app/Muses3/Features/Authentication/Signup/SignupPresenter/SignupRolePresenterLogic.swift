import Foundation // Needed for async role-step submission flow and state updates.

extension SignupPresenter { // Extend existing presenter so role step follows established per-step file pattern.

    var selectedRole: SignupRoleOption? { // Derived selected-role helper maps flow state to canonical role option.
        guard let role = flow.role else { return nil }
        return SignupRoleOption.fromBackendValue(role)
    }

    var canContinueFromRole: Bool { // Continue button should enable only with selected role, draft id, and no in-flight request.
        guard flow.draftId != nil else { return false }
        guard flow.role != nil else { return false }
        return isLoading == false
    }

    func selectRole(_ role: SignupRoleOption) { // Persists tapped role option in shared flow state.
        errorMessage = nil
        trackSignupCTA("select_role", screen: "role", draftID: flow.draftId, extra: ["operation": "select_role", "role": role.backendValue])
        flow.role = role.backendValue
        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "role", from: "unselected", to: role.backendValue, metadata: signupPresenterMetadata(screen: "role", draftID: flow.draftId, extra: ["operation": "select_role"]))
    }

    func submitRoleStep() async { // Submits selected role to backend and advances using server-authoritative next step.
        errorMessage = nil
        trackSignupCTA("continue", screen: "role", draftID: flow.draftId, extra: ["operation": "signup_role"])

        guard let draftId = flow.draftId else {
            errorMessage = "This signup draft is missing. Please start again."
            trackSignupUserVisibleError("draft_missing", screen: "role", extra: ["operation": "signup_role"])
            return
        }

        guard let role = flow.role else {
            errorMessage = "Please select a role."
            trackSignupValidationFailure("role", reason: "required", screen: "role", draftID: draftId, extra: ["operation": "signup_role"])
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let response = try await interactor.submitSignupRole(
                draftId: draftId,
                role: role
            )

            flow.role = response.role
            moveToStep(named: response.nextStep)
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "role", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "role", draftID: draftId, extra: ["operation": "signup_role", "next_step": response.nextStep]))
        } catch {
            errorMessage = map(error: error)
            trackSignupUserVisibleError("signup_role_failed", screen: "role", draftID: draftId, extra: ["operation": "signup_role"])
        }
    }
}
