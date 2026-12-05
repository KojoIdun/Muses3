//
//  SignupPresenter.swift
//  Muses
//
//  Created by Kojo  on 3/8/26.
//
//  Presenter for the shared signup flow.
//
//  Responsibilities:
//  - own UI-facing state for the current signup slices
//  - update SignupFlowState after successful backend responses
//  - expose shared computed state for the current signup step views
//
//  Important:
//  - this object does not render UI
//  - this object does not construct networking clients
//  - this object does not own SwiftUI navigation stacks directly
//

import Foundation // Needed for UUID, Date, Locale, NSRegularExpression, and String processing used by signup flow coordination.
import SwiftUI // Needed because the presenter is an ObservableObject observed by SwiftUI views.
import Combine // Needed for ObservableObject support and published state.

@MainActor // All published UI state changes must happen on the main actor because SwiftUI observes this object.
final class SignupPresenter: BasePresenter { // Concrete presenter for the signup flow.

    // MARK: - Username UI State

    enum SignupUsernameStatus: Equatable { // Single source of truth for username field state so the view can render indicator + message consistently.
        case idle // Nothing should be shown yet because user has not reached a checkable valid state.
        case invalid(message: String) // Local validation failed so a user-safe validation message should be shown.
        case checking // Server availability request is in flight so the view should show a spinner.
        case available // Username is valid and available so the view should show the success indicator.
        case unavailable(message: String) // Server rejected availability so the view should show a red failure indicator and message.
    }

    // MARK: - Password UI State

    enum SignupPasswordStatus: Equatable { // Single source of truth for password-field rendering so the view never has to combine scattered booleans.
        case idle // Neutral state before the user has entered meaningful input.
        case invalid(message: String) // Invalid state carries the exact inline requirements message the view should show.
        case valid // Valid state lets the view show a green acceptance indicator.
    }

    enum SignupConfirmPasswordStatus: Equatable { // Single source of truth for confirm-password rendering so the view never has to combine scattered booleans.
        case idle // Neutral state before the user has entered meaningful input.
        case invalid(message: String) // Invalid state carries the exact mismatch message the view should show.
        case valid // Valid state lets the view show a green acceptance indicator.
    }
    
    enum SignupDisplayNameStatus: Equatable { // Single source of truth for display-name rendering so the view never has to combine scattered booleans.
        case idle // Neutral state before the user has entered meaningful input.
        case invalid(message: String) // Invalid state carries the exact inline requirements message the view should show.
        case valid // Valid state lets the view show a green acceptance indicator.
    }

    // MARK: - Dependencies

     let interactor: SignupInteracting // Interactor performs business logic and backend communication for signup start, verification, and username availability.
     let flow: SignupFlowState // Shared flow state stores cross-screen signup progress and draft identity.
     let router: any Routing // Router is injected now so future flow exits or safe reroutes can be centralized without rewriting this type.
     let telemetry: AuthenticationFeatureTelemetry
     let locationPermissionClient: any SignupLocationPermissionProviding // Location-permission boundary keeps CoreLocation details out of view logic.

    // MARK: - Published UI State

    @Published var identifierInput: String // Shared identifier field state used by the identifier entry screen.
    @Published var verificationCodeInput: String // Shared verification code field state used by the verify-identifier screen.
    @Published var usernameInput: String // Shared username field state used by the username screen.
    @Published  var usernameStatus: SignupUsernameStatus // Read-only to views from the outside so state changes stay centralized in the presenter.
    @Published var errorMessage: String? // User-safe error state shown by signup step views when validation or networking fails.
    @Published var resendCooldownRemaining: Int // Remaining seconds before the resend button becomes enabled again.
    @Published var verificationExpiresRemaining: Int? // Remaining seconds before the active verification code expires when the backend provided an expiry.
    @Published var isVerificationChallengeExpired: Bool // Tracks whether the active verification challenge has expired according to backend timing.
    @Published var isResendingCode: Bool // Tracks whether a resend request is currently in flight so duplicate taps are blocked.

    @Published var passwordInput: String // Shared password field state used by the password step.
    @Published var confirmPasswordInput: String // Shared confirm-password field state used by the password step.
    @Published  var passwordStatus: SignupPasswordStatus // Read-only from outside so password validation state stays centralized in the presenter.
    @Published  var confirmPasswordStatus: SignupConfirmPasswordStatus // Read-only from outside so confirm-password validation state stays centralized in the presenter.

    @Published  var passwordBoundaryMessage: String? // Transient field-boundary message explains rejected password input such as blocked characters or hard length cap.
    @Published  var confirmPasswordBoundaryMessage: String? // Transient field-boundary message explains rejected confirm-password input such as blocked characters or hard length cap.
    
    @Published var displayNameInput: String // Shared display-name field state used by the display-name step.
    @Published var displayNameStatus: SignupDisplayNameStatus // Read-only from outside so display-name validation stays centralized in the presenter.
    @Published var displayNameBoundaryMessage: String? // Transient boundary message explains rejected display-name input such as blocked control characters or hard length cap.

    @Published var isRequestingLocationPermission: Bool // Tracks whether the iOS location-permission prompt/lookup workflow is currently running.
    

    // MARK: - Completion Callback

    /// Called when signup finishes successfully and the server returns an auth token.
    /// The assembly wires this to SessionManager so the app transitions directly to the home feed
    /// without requiring a separate login step.
    var onSignupCompleted: ((UserID, String, Date, String?, Date?) -> Void)?
    // Parameters: userID, accessToken, accessTokenExpiresAt, refreshToken?, refreshTokenExpiresAt?

    // MARK: - Request Coordination

     var latestUsernameCheckValue: String? // Tracks the exact sanitized username currently being checked so stale async responses can be ignored safely.
     var usernameAvailabilityTask: Task<Void, Never>? // Debounced username-check task so typing continuously rechecks without flooding the backend.
     var verificationTimingTimer: AnyCancellable? // One-second timer used to drive resend cooldown and verification-expiry labels while the verify screen is active.

    // MARK: - Init

    init(
        interactor: SignupInteracting, // Injected protocol keeps the presenter testable and decoupled from the concrete interactor.
        flow: SignupFlowState, // Injected shared flow state lets the presenter coordinate state across screens safely.
        router: any Routing, // Injected router keeps future routing extensible without pushing navigation into views.
        telemetry: AuthenticationFeatureTelemetry,
        locationPermissionClient: (any SignupLocationPermissionProviding)? = nil // Optional override allows tests to inject a fake while defaulting to the live client inside the main-actor initializer.
    ) {
        self.interactor = interactor // Store business-logic dependency because signup flow work depends on it.
        self.flow = flow // Store shared flow dependency because successful calls must update draft and step state.
        self.router = router // Store router dependency for future flow exits and safe fallbacks.
        self.telemetry = telemetry
        self.locationPermissionClient = locationPermissionClient ?? SignupLocationPermissionClient() // Resolve default dependency on the main actor so actor-isolated construction stays valid.
        self.identifierInput = "" // Start identifier input empty so the identifier screen has deterministic initial state.
        self.verificationCodeInput = "" // Start verification input empty so the verify screen has deterministic initial state.
        self.usernameInput = "" // Start username input empty so the username screen has deterministic initial state.
        self.usernameStatus = .idle // Username field should begin in a neutral state before the user types.
        self.errorMessage = nil // No error should be shown initially.
        self.latestUsernameCheckValue = nil // No username availability request should be tracked initially.
        self.usernameAvailabilityTask = nil // No debounced username-check task should exist initially.
        self.resendCooldownRemaining = 0 // Resend cooldown should be seeded from backend timing once the verification challenge exists.
        self.verificationExpiresRemaining = nil // Verification expiry should remain unknown until the backend returns challenge timing.
        self.isVerificationChallengeExpired = false // No challenge exists initially, so expiry should be false.
        self.isResendingCode = false // No resend request is in flight initially.

        self.passwordInput = "" // Start password input empty so the password screen has deterministic initial state.
        self.confirmPasswordInput = "" // Start confirm-password input empty so the password screen has deterministic initial state.
        self.passwordStatus = .idle // Password field should begin neutral before the user types.
        self.confirmPasswordStatus = .idle // Confirm-password field should begin neutral before the user types.
        self.passwordBoundaryMessage = nil // Start with no boundary message because the user has not attempted blocked input yet.
        self.confirmPasswordBoundaryMessage = nil // Start with no boundary message because the user has not attempted blocked input yet.
        
        self.displayNameInput = "" // Start display-name input empty so the display-name screen has deterministic initial state.
        self.displayNameStatus = .idle // Display-name field should begin neutral before the user types.
        self.displayNameBoundaryMessage = nil // Start with no boundary message because the user has not attempted blocked input yet.
        self.isRequestingLocationPermission = false // No iOS permission request should be in flight initially.
        super.init()
    }

    // MARK: - Accessors

    var currentMethod: String? { // Exposes current selected signup method to views in a read-only way.
        flow.method // Delegate to shared flow state so the presenter does not duplicate source-of-truth state.
    }

    var canContinueFromIdentifier: Bool { // Derived UI state allows the continue button to reflect whether the current identifier is sufficiently complete.
        guard let method = flow.method else { return false } // Without a chosen method, the identifier screen should never be submittable.

        if method == "phone" { // Phone path should only enable continue when a full 10-digit US number exists.
            return extractPhoneDigits(from: identifierInput).count == PhoneInputPolicy.maximumDigits // Exactly 10 digits means the current masked input is complete enough to submit.
        }

        if method == "email" { // Email path should only enable continue when the current text passes practical email validation.
            return isValidEmail(identifierInput) // Use the same validation logic as submit-time checks so UI state and submit behavior stay consistent.
        }

        return false // Unsupported or unknown methods must not enable the continue button.
    }

    var canSubmitVerificationCode: Bool { // Verify button should only enable when exactly 6 digits exist and no request is in flight.
        verificationCodeInput.count == SignupInputPolicy.verificationCodeLength && isLoading == false
    }

    var canResendVerificationCode: Bool { // Resend should only enable when cooldown is over, a resend is not in flight, and verification context exists.
        guard flow.draftId != nil else { return false } // Resend cannot happen without a draft id.
        guard let method = flow.verificationMethod, method == "email" || method == "phone" else { return false } // Resend needs a supported verification method.
        return resendCooldownRemaining == 0 && isResendingCode == false && isLoading == false // All resend preconditions must hold simultaneously.
    }

    var resendButtonTitle: String { // Button or title text should reflect cooldown state clearly.
        if resendCooldownRemaining > 0 { // Cooldown state should show the remaining seconds.
            return "Resend code in \(resendCooldownRemaining)s" // Countdown text makes the wait state explicit.
        }
        if isResendingCode { // Active resend should show activity-specific copy.
            return "Resending..." // Activity label tells the user the resend request is in flight.
        }
        return "Resend code" // Idle state shows the standard action title.
    }

    var usernameMessage: String? { // Derived helper exposes the inline username message for the field.
        switch usernameStatus { // Switch over the single username state source of truth to avoid conflicting booleans.
        case .invalid(let message): return message // Local validation message should be shown below the field.
        case .unavailable(let message): return message // Server unavailable message should be shown below the field.
        case .idle, .checking, .available: return nil // No inline message should be shown in neutral, loading, or success state.
        }
    }

    var canContinueFromUsername: Bool { // Derived UI state enables the username continue button only when the username is fully accepted.
        guard flow.draftId != nil else { return false } // Username step cannot submit safely unless a draft id exists.
        if case .available = usernameStatus { return isLoading == false } // Continue should be enabled only when server availability succeeded and no other request is in flight.
        return false // Any other username state must keep continue disabled.
    }

    var passwordRequirementsMessage: String? { // Derived helper exposes the inline password requirements message for the first field.
        switch passwordStatus { // Switch over the single password state source of truth so the view stays simple and deterministic.
        case .invalid(let message): return message // Invalid password should show the requirements message below the field.
        case .idle, .valid: return nil // Neutral and valid states should not show an inline requirements message.
        }
    }

    var confirmPasswordMessage: String? { // Derived helper exposes the inline confirm-password mismatch message for the second field.
        switch confirmPasswordStatus { // Switch over the single confirm-password state source of truth so the view stays simple and deterministic.
        case .invalid(let message): return message // Invalid confirm state should show the mismatch message below the field.
        case .idle, .valid: return nil // Neutral and valid states should not show an inline mismatch message.
        }
    }

    var canContinueFromPassword: Bool { // Continue button should only enable when both password fields are valid and no request is in flight.
        guard flow.draftId != nil else { return false } // Password submission cannot happen safely without an authoritative draft id.
        guard isLoading == false else { return false } // Loading state must block duplicate submissions.
        guard case .valid = passwordStatus else { return false } // First field must be fully valid before continue can enable.
        guard case .valid = confirmPasswordStatus else { return false } // Second field must fully match before continue can enable.
        return true // All required conditions are satisfied, so the continue button can safely enable.
    }
    
    var displayNameMessage: String? { // Derived helper exposes the inline display-name requirements message for the field.
        switch displayNameStatus { // Switch over the single display-name state source of truth so the view stays simple and deterministic.
        case .invalid(let message): return message // Invalid display name should show the exact requirements message below the field.
        case .idle, .valid: return nil // Neutral and valid states should not show an inline error message.
        }
    }

    var canContinueFromDisplayName: Bool { // Continue button should only enable when the display name is valid and no request is in flight.
        guard flow.draftId != nil else { return false } // Display-name submission cannot happen safely without an authoritative draft id.
        guard isLoading == false else { return false } // Loading state must block duplicate submissions.
        guard case .valid = displayNameStatus else { return false } // Field must be fully valid before continue can enable.
        return true // All required conditions are satisfied, so the continue button can safely enable.
    }


    func trackScreenEntered(for step: SignupStep) {
        telemetry.presenterScreenEntered(flow: "signup", screen: String(describing: step), metadata: signupPresenterMetadata(screen: String(describing: step), step: step))
    }

    func signupPresenterMetadata(
        screen: String,
        step: SignupStep? = nil,
        draftID: UUID? = nil,
        extra: [String: String] = [:]
    ) -> [String: String] {
        var metadata = extra
        metadata["screen"] = screen
        metadata["current_step"] = String(describing: step ?? flow.step)
        if let draftID = draftID ?? flow.draftId {
            metadata["draft_id"] = draftID.uuidString
        }
        return metadata
    }

    func trackSignupCTA(_ cta: String, screen: String? = nil, step: SignupStep? = nil, draftID: UUID? = nil, extra: [String: String] = [:]) {
        let resolvedScreen = screen ?? String(describing: step ?? flow.step)
        telemetry.presenterCTATapped(flow: "signup", screen: resolvedScreen, cta: cta, metadata: signupPresenterMetadata(screen: resolvedScreen, step: step, draftID: draftID, extra: extra))
    }

    func trackSignupValidationFailure(_ field: String, reason: String, screen: String? = nil, step: SignupStep? = nil, draftID: UUID? = nil, extra: [String: String] = [:]) {
        let resolvedScreen = screen ?? String(describing: step ?? flow.step)
        telemetry.presenterValidationFailed(flow: "signup", screen: resolvedScreen, field: field, reason: reason, metadata: signupPresenterMetadata(screen: resolvedScreen, step: step, draftID: draftID, extra: extra))
    }

    func trackSignupUserVisibleError(_ reason: String, screen: String? = nil, step: SignupStep? = nil, draftID: UUID? = nil, extra: [String: String] = [:]) {
        let resolvedScreen = screen ?? String(describing: step ?? flow.step)
        telemetry.presenterUserVisibleErrorShown(flow: "signup", screen: resolvedScreen, reason: reason, metadata: signupPresenterMetadata(screen: resolvedScreen, step: step, draftID: draftID, extra: extra))
    }

    @Published var recoveryMessage: String?
    @Published var canRetryRecovery = false
    @Published var canStartSignupOver = false
    @Published var isRestoringDraft = false

    func openSignup() async {
        guard case .landing = router.root, router.path.isEmpty, !isRestoringDraft else { return }
        do {
            if try SignupDraftCheckpoint.read() == nil {
                router.push(.signupBirthday)
            } else {
                await restoreSignupDraft()
            }
        } catch {
            showRecoveryRetry()
        }
    }

    func restoreSignupDraft() async {
        guard case .landing = router.root,
              router.path.isEmpty || router.path.last == .signupBirthday,
              !isRestoringDraft, !isLoading, !isResendingCode else { return }
        let originalPath = router.path
        let originalDraftID = flow.draftId
        let originalStep = flow.step

        isRestoringDraft = true
        defer { isRestoringDraft = false }
        do {
            guard let checkpoint = try SignupDraftCheckpoint.read() else { return }
            let result = try await interactor.resumeSignupDraft(checkpoint.draftId)
            guard !Task.isCancelled,
                  case .landing = router.root, router.path == originalPath,
                  flow.draftId == originalDraftID, flow.step == originalStep,
                  try SignupDraftCheckpoint.read() == checkpoint else { return }

            switch result.outcome {
            case .active:
                guard let step = result.currentStep, let expiry = result.expiresAt else {
                    showRecoveryRetry()
                    return
                }
                flow.draftId = checkpoint.draftId
                flow.draftToken = checkpoint.credential
                flow.draftExpiresAt = expiry
                flow.method = result.method
                flow.verificationMethod = result.method
                if originalDraftID == nil {
                    flow.birthday = result.birthday
                    flow.email = result.method == "email" ? result.destination : nil
                    flow.phone = result.method == "phone" ? result.destination : nil
                    usernameInput = result.username ?? ""
                    displayNameInput = result.displayName ?? ""
                    flow.displayName = result.displayName
                }
                flow.verificationChallengeExpiresAt = result.verificationExpiresAt
                flow.verificationResendAvailableAt = result.resendAvailableAt
                moveToStep(named: step)
                if flow.step == .verifyIdentifier { startVerificationTimingCountdown() }
                if originalPath.isEmpty { router.push(.signupBirthday) }
            case .completed, .expired, .cancelled, .missing:
                try finishDraftRecovery(checkpoint, outcome: result.outcome)
            }
        } catch {
            guard !Task.isCancelled, case .landing = router.root, router.path == originalPath else { return }
            showRecoveryRetry()
        }
    }

    func handleUnavailableDraft(_ id: UUID, outcome: SignupDraftResumeResponse.Outcome) {
        guard case .landing = router.root, router.path.last == .signupBirthday, flow.draftId == id else { return }
        do {
            guard let checkpoint = try SignupDraftCheckpoint.read(), checkpoint.draftId == id else { return }
            try finishDraftRecovery(checkpoint, outcome: outcome)
        } catch {
            showRecoveryRetry()
        }
    }

    private func finishDraftRecovery(
        _ checkpoint: SignupDraftCheckpoint, outcome: SignupDraftResumeResponse.Outcome
    ) throws {
        switch outcome {
        case .active:
            break
        case .completed:
            try leaveUnavailableDraft(checkpoint, message: "Your account was created. Sign in to continue.")
            router.push(.login)
        case .expired, .cancelled, .missing:
            let message = outcome == .expired
                ? "Your signup expired. Please start again."
                : "This signup is no longer available. Please start again."
            try leaveUnavailableDraft(checkpoint, message: message)
        }
    }

    private func showRecoveryRetry() {
        canStartSignupOver = router.path.last == .signupBirthday
        canRetryRecovery = true
        recoveryMessage = "We couldn’t check your saved signup. Please try again."
    }

    private func leaveUnavailableDraft(_ checkpoint: SignupDraftCheckpoint, message: String) throws {
        try SignupDraftCheckpoint.clear(draftId: checkpoint.draftId)
        resetForFreshSignupStart()
        router.setRoot(.landing)
        canRetryRecovery = false
        canStartSignupOver = false
        recoveryMessage = message
    }

    func startSignupOver() {
        resetForFreshSignupStart()
        recoveryMessage = nil
        canRetryRecovery = false
        canStartSignupOver = false
        router.setRoot(.landing)
    }

    func onTapSignupBack() async { // Handles header back action using server-authoritative rollback when a draft already exists.
        trackSignupCTA("back", draftID: flow.draftId)

        errorMessage = nil

        if flow.step == .birthday { // First step should exit signup flow back to login stack.
            resetForFreshSignupStart() // Exiting at the first step should clear any stale local/signup state so reopening starts clean.
            router.pop()
            return
        }

        guard let draftId = flow.draftId else {
            flow.back()
            return
        }

        do {
            let response = try await interactor.moveSignupDraftBack(draftId: draftId)
            flow.draftExpiresAt = response.expiresAt
            moveToStep(named: response.currentStep)

            switch flow.step {
            case .password:
                flow.displayName = nil
                displayNameInput = ""
            case .username:
                passwordInput = ""
                confirmPasswordInput = ""
                passwordStatus = .idle
                confirmPasswordStatus = .idle
            case .verifyIdentifier:
                usernameInput = ""
                usernameStatus = .idle
            case .identifier:
                try SignupDraftCheckpoint.clear(draftId: draftId)
                verificationCodeInput = ""
                flow.verificationMethod = flow.method
                flow.draftId = nil
                flow.draftToken = nil
                flow.draftExpiresAt = nil
            case .displayName:
                flow.locationPermissionGranted = nil
                flow.locationCountryCode = nil
                flow.locationRegionCode = nil
                flow.locationCity = nil
            case .location:
                flow.role = nil
            case .role:
                flow.fashionInterests = []
            case .interests:
                flow.profilePhotoUploadKey = nil
            case .profilePhoto:
                flow.hasAcceptedTCPP = false
            case .guidelines:
                break
            default:
                break
            }
        } catch {
            guard flow.draftId == draftId, router.path.last == .signupBirthday else { return }
            let message = map(error: error)
            errorMessage = message
            canRetryRecovery = false
            canStartSignupOver = true
            recoveryMessage = message
            trackSignupUserVisibleError("move_back_failed", draftID: draftId)
        }
    }

    // MARK: - Shared Helpers

     func moveToStep(named rawStep: String) { // Converts backend next-step strings into local SignupStep values.

        let previousStep = String(describing: flow.step)
        let previousSignupStep = flow.step
        let sanitizedStep = rawStep // Backend step names are still untrusted input at the decoding boundary and should be normalized before matching.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so comparisons remain deterministic.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so matching is deterministic across devices.

        switch sanitizedStep { // Explicit mapping keeps client or server step-name drift visible and testable.
        case "birthday":
            flow.step = .birthday
        case "method":
            flow.step = .method
        case "identifier":
            flow.step = .identifier
        case "verify_identifier", "verifyidentifier", "verify-identifier": // Support the backend's expected snake-case name plus defensive variants.
            flow.step = .verifyIdentifier // Move to the draft-bound verification code screen after signup start succeeds.
        case "username": // Current backend should return username after successful identifier verification.
            flow.step = .username // Move to username step when backend explicitly says so.
        case "password": // Defensive mapping for future backend variations.
            flow.step = .password // Move to password step if instructed by backend.
        case "display_name", "displayname", "display-name": // Defensive mapping for future backend variations.
            flow.step = .displayName // Move to display-name step if instructed by backend.
        case "location":
            flow.step = .location
        case "role":
            flow.step = .role
        case "signup_interests", "signupinterests", "signup-interests":
            flow.step = .interests
        case "profile_photo", "profilephoto", "profile-photo":
            flow.step = .profilePhoto
        case "guidelines":
            flow.step = .guidelines
        case "completed":
            resetForFreshSignupStart() // Completed signup must retire the previous draft locally so tapping Signup again starts a brand-new draft flow.
            router.pop()
        default: // Unknown next-step values should fail safely instead of crashing or advancing incorrectly.
            flow.step = .verifyIdentifier // Current safest fallback in this unfinished flow is to remain on verification.
        }

        if previousSignupStep == .verifyIdentifier && flow.step != .verifyIdentifier { // Leaving the verify step means its OTP timing should not continue mutating later signup screens.
            stopVerificationTimingCountdown(clearBackendDeadlines: true) // Clear both timer work and backend challenge timing so the next verify session starts from fresh server data.
        } else if previousSignupStep != .verifyIdentifier && flow.step == .verifyIdentifier { // Entering verify from another step should always render from current backend timing immediately.
            refreshVerificationTimingState() // Seed the countdown labels from stored server timestamps before any timer restart decision.
        }

        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "flow", from: previousStep, to: String(describing: flow.step), metadata: signupPresenterMetadata(screen: "flow", extra: ["previous_step": previousStep, "next_step": String(describing: flow.step)]))
    }

    /// Resets presenter-owned UI state + flow draft state so a subsequent signup entry starts from a clean birthday step.
    func resetForFreshSignupStart() {
        stopVerificationTimingCountdown(clearBackendDeadlines: true) // Fresh signup should never carry stale OTP timers or backend challenge deadlines.
        usernameAvailabilityTask?.cancel() // Cancel pending username checks so stale async completions cannot mutate the next signup attempt.
        usernameAvailabilityTask = nil
        latestUsernameCheckValue = nil

        identifierInput = ""
        verificationCodeInput = ""
        usernameInput = ""
        passwordInput = ""
        confirmPasswordInput = ""
        displayNameInput = ""

        usernameStatus = .idle
        passwordStatus = .idle
        confirmPasswordStatus = .idle
        displayNameStatus = .idle

        passwordBoundaryMessage = nil
        confirmPasswordBoundaryMessage = nil
        displayNameBoundaryMessage = nil

        setLoading(false)
        isResendingCode = false
        isRequestingLocationPermission = false
        isVerificationChallengeExpired = false
        resendCooldownRemaining = 0
        verificationExpiresRemaining = nil
        errorMessage = nil

        if let draftId = flow.draftId { try? SignupDraftCheckpoint.clear(draftId: draftId) }
        flow.cancel() // Clears draft id/token, submitted step data, legal acceptance, and returns the flow to birthday.
    }

     func sanitizeMethod(_ raw: String) -> String { // Centralized method normalization avoids duplicated logic and future inconsistencies.
        raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from picker or button string values.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale for deterministic supported-value matching.
    }

     func sanitizeIdentifier(_ raw: String, for method: String) -> String { // Centralized identifier sanitation ensures consistent boundary behavior.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted emails or phone numbers.

        if method == "email" { // Email normalization should preserve the semantic email value while lowercasing for deterministic comparisons.
            return trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase email because backend comparisons and uniqueness checks are case-insensitive.
        }

        if method == "phone" { // Phone normalization should reduce user formatting noise before transport.
            return extractPhoneDigits(from: trimmed) // Submit phone to backend as pure digits so transport contract stays clean and predictable.
        }

        return trimmed // Fallback preserves trimmed input if the method somehow falls outside the currently supported set.
    }

     func sanitizeUsername(_ raw: String) -> String { // Centralized username sanitation ensures the field never stores disallowed characters or oversized values.
        let lowered = raw // Begin with the raw input because every character entering the app must be treated as untrusted.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so copy-paste behaves predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase username to keep client or server uniqueness comparisons deterministic.

        let filtered = lowered.filter { character in // Character-level filtering prevents invalid characters from persisting in the field at all.
            character.isLetter || character.isNumber || character == "_" // Allow only letters, digits, and underscore for a conservative username policy aligned with a typical backend rule set.
        }

        return String(filtered.prefix(SignupInputPolicy.maximumUsernameLength)) // Cap at 30 characters so the UI cannot exceed the current backend maximum length.
    }
    
    func sanitizeDisplayName(_ raw: String) -> String { // Centralized display-name sanitation ensures the field never stores control characters, newline junk, or oversized content.
        let trimmed = raw // Begin with the raw input because every character entering the app must be treated as untrusted.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so copy-paste behaves predictably.

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in // Scalar-level filtering prevents invisible control characters from persisting in the field state.
            CharacterSet.controlCharacters.contains(scalar) == false // Reject control characters because they can break rendering, transport, and storage behavior.
        }

        let filtered = String(String.UnicodeScalarView(filteredScalars)) // Rebuild the string after removing disallowed control characters so the field contains only safe visible content.
        let collapsedWhitespace = filtered.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression) // Collapse repeated internal whitespace so storage remains readable and deterministic.

        return String(collapsedWhitespace.prefix(SignupInputPolicy.maximumDisplayNameLength)) // Cap at 64 characters so the UI cannot exceed the chosen display-name maximum length.
    }

    func validateDisplayNameLocally(_ value: String) -> String? { // Local display-name validation prevents obviously invalid values from hitting the network.
        guard value.isEmpty == false else { return "Display name is required." } // Empty values should produce a direct actionable message.
        guard value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { return "Display name is required." } // All-whitespace values should fail even if raw characters were entered.
        guard value.count <= SignupInputPolicy.maximumDisplayNameLength else { return "Display name must be \(SignupInputPolicy.maximumDisplayNameLength) characters or fewer." } // Maximum length must be enforced locally so the UI stays aligned with server truth.
        guard displayNameContainsOnlyAllowedCharacters(value) else { return "Display name can only contain letters, numbers, spaces, and basic punctuation." } // Special characters must be rejected to keep display names safe and readable.
        return nil // Nil means local validation passed and the value may proceed to server submission.
    }

    private func displayNameContainsOnlyAllowedCharacters(_ value: String) -> Bool {
        let allowedCharacterSet = CharacterSet.letters.union(CharacterSet.decimalDigits).union(CharacterSet(charactersIn: AuthInputPolicy.DisplayName.allowedCharacters))
        let valueCharacterSet = CharacterSet(charactersIn: value)
        return valueCharacterSet.isSubset(of: allowedCharacterSet)
    }

     func validateUsernameLocally(_ value: String) -> String? { // Local username validation prevents obvious invalid values from hitting the network.

        guard value.isEmpty == false else { return "Username is required." } // Empty values should produce a direct actionable message.
        guard value.count >= SignupInputPolicy.minimumUsernameLength else { return "Username must be at least \(SignupInputPolicy.minimumUsernameLength) characters." } // Mirror backend minimum length so the UI blocks too-short values immediately.
        guard value.count <= SignupInputPolicy.maximumUsernameLength else { return "Username must be \(SignupInputPolicy.maximumUsernameLength) characters or fewer." } // Mirror backend maximum length so the UI stays aligned with server truth.

        let firstCharacter = value.first // Inspect the first character because many username policies require a letter at the start.
        guard let firstCharacterUnwrapped = firstCharacter else { return "Username is required." } // Defensive fallback handles impossible empty-state drift safely.
        guard firstCharacterUnwrapped.isLetter else { return "Username must start with a letter." } // Require a letter first so usernames stay readable and consistent.

        let allowedPattern = #"^[a-z][a-z0-9_]{2,29}$"# // Practical regex matches lowercase usernames that begin with a letter and then allow lowercase letters, digits, and underscores.
        let range = NSRange(location: 0, length: value.utf16.count) // NSRegularExpression uses UTF-16 range indexing.
        guard let regex = try? NSRegularExpression(pattern: allowedPattern, options: []) else { return "Username is invalid." } // If regex creation somehow fails, validation should safely fail closed.
        let match = regex.firstMatch(in: value, options: [], range: range) // Test the whole value against the allowed username pattern.

        guard match != nil else { return "Use only letters, numbers, and underscores." } // Return a direct user-safe message for character-policy failures.

        return nil // Nil means local validation passed and the value may proceed to server availability checking.
    }

     func extractPhoneDigits(from raw: String) -> String { // Converts arbitrary typed or pasted phone input into the exact 10-digit value used by the UI mask and submission pipeline.
        let digitsOnly = raw.filter { character in // Filtering at the character level rejects letters and punctuation before they can affect phone state.
            character.isNumber // Keep only numeric characters because this field accepts digits only.
        }
        return String(digitsOnly.prefix(PhoneInputPolicy.maximumDigits)) // Cap at 10 digits because the current slice supports a US 10-digit number only.
    }

     func formatUSPhoneFromDigits(_ digits: String) -> String { // Converts 0...10 digits into the exact 123-456-7890 visible format.

        let characters = Array(digits) // Array conversion simplifies deterministic segment slicing.

        if characters.isEmpty { // Empty digits should produce an empty visible field so deletion behaves naturally.
            return "" // Clean empty state for a cleared field.
        }

        if characters.count <= PhoneInputPolicy.firstSegmentLength { // First segment remains plain digits until the user exceeds three numbers.
            return String(characters) // No dash yet because the first segment is still in progress.
        }

        if characters.count <= (PhoneInputPolicy.firstSegmentLength + PhoneInputPolicy.secondSegmentLength) { // Second segment begins after the first three digits.
            let firstGroup = String(characters[0..<PhoneInputPolicy.firstSegmentLength]) // First three digits become the first segment.
            let secondGroup = String(characters[PhoneInputPolicy.firstSegmentLength..<characters.count]) // Remaining digits become the middle segment while still in progress.
            return "\(firstGroup)-\(secondGroup)" // Insert the first dash automatically after the third digit.
        }

        let firstGroup = String(characters[0..<PhoneInputPolicy.firstSegmentLength]) // First three digits remain the first segment.
        let secondGroup = String(characters[PhoneInputPolicy.firstSegmentLength..<(PhoneInputPolicy.firstSegmentLength + PhoneInputPolicy.secondSegmentLength)]) // Next three digits become the middle segment.
        let thirdGroup = String(characters[(PhoneInputPolicy.firstSegmentLength + PhoneInputPolicy.secondSegmentLength)..<characters.count]) // Remaining digits become the final segment.
        return "\(firstGroup)-\(secondGroup)-\(thirdGroup)" // Insert both dashes for the completed US-style phone mask.
    }

     func isValidEmail(_ value: String) -> Bool { // Practical email validator rejects obvious malformed input while avoiding an overcomplicated RFC parser at the client layer.

        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines) // Normalize edge whitespace before validation.
        guard trimmed.isEmpty == false else { return false } // Empty email must be rejected.

        guard trimmed.count <= SignupInputPolicy.maximumEmailLength else { return false } // Practical maximum email length prevents pathological input.
        guard trimmed.contains(" ") == false else { return false } // Spaces should never appear in a valid email.
        guard trimmed.contains("..") == false else { return false } // Double dots are a common malformed pattern and should be rejected early.

        let parts = trimmed.split(separator: "@", omittingEmptySubsequences: false) // Split around @ to enforce exactly one local or domain separator.
        guard parts.count == 2 else { return false } // Valid practical email should have exactly one @.
        guard parts[0].isEmpty == false else { return false } // Local part before @ must not be empty.
        guard parts[1].isEmpty == false else { return false } // Domain part after @ must not be empty.

        let localPart = String(parts[0]) // Convert local part back to String for easier validation.
        let domainPart = String(parts[1]) // Convert domain part back to String for easier validation.

        guard localPart.hasPrefix(".") == false else { return false } // Local part must not begin with a dot.
        guard localPart.hasSuffix(".") == false else { return false } // Local part must not end with a dot.
        guard domainPart.hasPrefix(".") == false else { return false } // Domain must not begin with a dot.
        guard domainPart.hasSuffix(".") == false else { return false } // Domain must not end with a dot.
        guard domainPart.contains(".") else { return false } // Domain must contain at least one dot so values like test@localhost do not pass in this signup flow.

        let pattern = #"^[A-Z0-9a-z.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9a-z-]+(?:\.[A-Z0-9a-z-]+)+$"# // Practical regex covers mainstream email formats without trying to fully implement the RFC.
        let range = NSRange(location: 0, length: trimmed.utf16.count) // NSRegularExpression works with UTF-16 ranges.
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return false } // If regex creation somehow fails, validation should safely fail closed.
        let match = regex.firstMatch(in: trimmed, options: [], range: range) // Test the entire email against the practical pattern.
        return match != nil // Return true only when the email matches the practical validation rule set.
    }

     func map(error: Error) -> String { // Converts thrown errors into user-safe messages for the UI.

        if let appError = error as? AppError { // Networking pipeline normalizes failures to AppError, so preserve typed handling instead of blindly surfacing raw transport text.
            if appError.code == .authVerificationFailed || appError.code == .authSessionExpired { // Verification failures can arrive through AppError after transport normalization.
                let signal = VerificationFailureSignalClassifier.classify(appError, operation: .confirmCode) // Reuse shared verification classifier so invalid-code failures are shown with actionable copy.
                if signal.leaf == .invalidCode { // Wrong code should never render as a generic unauthorized error.
                    return signal.userMessage
                }
            }

            let sanitizedAppErrorMessage = sanitizedUserFacingErrorMessage(appError.message, fallback: "Unable to continue signup right now. Please try again.")
            if let contextualMessage = contextualSignupMessageOverride(for: sanitizedAppErrorMessage) { // Replace transport-generic fallback copy with step-aware UX messaging where possible.
                return contextualMessage
            }

            if flow.step == .guidelines, looksLikeGenericServerFailureMessage(sanitizedAppErrorMessage) { // Guidelines acceptance should avoid a vague "Server error" experience.
                return "Unable to accept terms right now. Please try again." // User-safe fallback keeps the legal step actionable.
            }

            return sanitizedAppErrorMessage
        }

        if let apiError = error as? APIClientError { // Typed API client errors can be mapped more precisely than unknown errors.
            switch apiError { // Keep messaging specific enough to help recovery without leaking technical details.
            case .invalidInput(let reason):
                let sanitizedReason = sanitizedUserFacingErrorMessage(reason, fallback: "Please check your input and try again.")
                return contextualSignupMessageOverride(for: sanitizedReason) ?? sanitizedReason
            case .transport: return "Network error. Check your connection and try again." // Transport failures should suggest a retry without leaking stack details.
            case .server(_, let reason):
                let sanitizedReason = sanitizedUserFacingErrorMessage(reason, fallback: "Unable to continue signup right now. Please try again.")
                return contextualSignupMessageOverride(for: sanitizedReason) ?? sanitizedReason
            case .unauthorized:
                return VerificationFailureSignalClassifier.classify(error, operation: .confirmCode).userMessage // Route through the verification error tree so invalid-code and unauthorized-request states are separated.
            case .decoding: return "App and server are out of sync. Please try again." // Decoding mismatch should surface as a safe contract-drift message.
            }
        }

        return "Unable to continue signup right now. Please try again." // Fallback unknown-error message keeps UI deterministic and safe.
    }

    private func looksLikeGenericServerFailureMessage(_ message: String) -> Bool { // Detects transport-generic copy that is not actionable for users.
        let normalized = message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized == "server error." || normalized == "server error" || normalized == "unauthorized." || normalized == "unauthorized"
    }

    private func sanitizedUserFacingErrorMessage(_ message: String, fallback: String) -> String { // Guards all signup screens against raw JSON payload leaks.
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return fallback }
        if (trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) {
            return fallback
        }
        return trimmed
    }

    private func contextualSignupMessageOverride(for message: String) -> String? { // Replaces non-actionable generic server copy with per-step user guidance discovered during signup-screen audit.
        guard looksLikeGenericSignupFailureMessage(message) else { return nil }

        switch flow.step {
        case .identifier:
            if flow.method == "email" { return "That email already belongs to an account." }
            if flow.method == "phone" { return "That phone number already belongs to an account." }
            return "Unable to continue with this identifier. Please check it and try again."
        case .username:
            return "That username is already taken."
        case .displayName:
            return "Display name is unavailable. Please choose a different display name."
        case .password:
            return "Unable to set this password. Please review the password requirements and try again."
        case .verifyIdentifier:
            return "That code is invalid or expired. Request a new code and try again."
        case .location:
            return "Unable to save location right now. Please try again."
        case .role:
            return "Unable to save role right now. Please try again."
        case .interests:
            return "Unable to save interests right now. Please try again."
        case .profilePhoto:
            return "Unable to save your profile photo right now. Please try again."
        case .guidelines:
            return "Unable to accept terms right now. Please try again."
        case .birthday, .method:
            return "Please review your information and try again."
        }
    }

    private func looksLikeGenericSignupFailureMessage(_ message: String) -> Bool { // Detects repeated fallback strings currently emitted when backend reason extraction fails.
        let normalized = message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "en_US_POSIX"))
        return normalized == "request could not be completed."
            || normalized == "request could not be completed"
            || normalized == "request has not been completed."
            || normalized == "request has not been completed"
            || normalized == "unable to continue signup right now. please try again."
            || normalized == "please check your input and try again."
    }
}
