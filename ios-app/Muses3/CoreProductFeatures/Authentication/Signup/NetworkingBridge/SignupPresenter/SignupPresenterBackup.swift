/*
//
//  SignupPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//
//  Presenter for the shared signup flow.
//
//  Responsibilities:
//  - own UI-facing state for the current signup slices
//  - sanitize and validate user input before delegating to the interactor
//  - update SignupFlowState after successful backend responses
//  - decide which step to show next based on backend next-step metadata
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
final class SignupPresenter: ObservableObject { // Concrete presenter for the signup flow.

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

    // MARK: - Dependencies

    private let interactor: SignupInteracting // Interactor performs business logic and backend communication for signup start, verification, and username availability.
    private let flow: SignupFlowState // Shared flow state stores cross-screen signup progress and draft identity.
    private let router: any Routing // Router is injected now so future flow exits or safe reroutes can be centralized without rewriting this type.

    // MARK: - Published UI State

    @Published var identifierInput: String // Shared identifier field state used by the identifier entry screen.
    @Published var verificationCodeInput: String // Shared verification code field state used by the verify-identifier screen.
    @Published var usernameInput: String // Shared username field state used by the username screen.
    @Published private(set) var usernameStatus: SignupUsernameStatus // Read-only to views from the outside so state changes stay centralized in the presenter.
    @Published private(set) var isLoading: Bool // Loading state prevents duplicate submissions while a request is in flight.
    @Published var errorMessage: String? // User-safe error state shown by signup step views when validation or networking fails.
    @Published private(set) var resendCooldownRemaining: Int // Remaining seconds before the resend button becomes enabled again.
    @Published private(set) var isResendingCode: Bool // Tracks whether a resend request is currently in flight so duplicate taps are blocked.

    @Published var passwordInput: String // Shared password field state used by the password step.
    @Published var confirmPasswordInput: String // Shared confirm-password field state used by the password step.
    @Published private(set) var passwordStatus: SignupPasswordStatus // Read-only from outside so password validation state stays centralized in the presenter.
    @Published private(set) var confirmPasswordStatus: SignupConfirmPasswordStatus // Read-only from outside so confirm-password validation state stays centralized in the presenter.

    @Published private(set) var passwordBoundaryMessage: String? // Transient field-boundary message explains rejected password input such as blocked characters or hard length cap.
    @Published private(set) var confirmPasswordBoundaryMessage: String? // Transient field-boundary message explains rejected confirm-password input such as blocked characters or hard length cap.

    // MARK: - Request Coordination

    private var latestUsernameCheckValue: String? // Tracks the exact sanitized username currently being checked so stale async responses can be ignored safely.
    private var resendCooldownTimer: AnyCancellable? // One-second timer used to drive the resend cooldown label while the verify screen is active.

    // MARK: - Init

    init(
        interactor: SignupInteracting, // Injected protocol keeps the presenter testable and decoupled from the concrete interactor.
        flow: SignupFlowState, // Injected shared flow state lets the presenter coordinate state across screens safely.
        router: any Routing // Injected router keeps future routing extensible without pushing navigation into views.
    ) {
        self.interactor = interactor // Store business-logic dependency because signup flow work depends on it.
        self.flow = flow // Store shared flow dependency because successful calls must update draft and step state.
        self.router = router // Store router dependency for future flow exits and safe fallbacks.
        self.identifierInput = "" // Start identifier input empty so the identifier screen has deterministic initial state.
        self.verificationCodeInput = "" // Start verification input empty so the verify screen has deterministic initial state.
        self.usernameInput = "" // Start username input empty so the username screen has deterministic initial state.
        self.usernameStatus = .idle // Username field should begin in a neutral state before the user types.
        self.isLoading = false // No request is in flight initially.
        self.errorMessage = nil // No error should be shown initially.
        self.latestUsernameCheckValue = nil // No username availability request should be tracked initially.
        self.resendCooldownRemaining = 30 // Verification screen should begin with a 30-second resend cooldown after signup start sends the initial code.
        self.isResendingCode = false // No resend request is in flight initially.

        self.passwordInput = "" // Start password input empty so the password screen has deterministic initial state.
        self.confirmPasswordInput = "" // Start confirm-password input empty so the password screen has deterministic initial state.
        self.passwordStatus = .idle // Password field should begin neutral before the user types.
        self.confirmPasswordStatus = .idle // Confirm-password field should begin neutral before the user types.
        self.passwordBoundaryMessage = nil // Start with no boundary message because the user has not attempted blocked input yet.
        self.confirmPasswordBoundaryMessage = nil // Start with no boundary message because the user has not attempted blocked input yet.
    }

    // MARK: - Accessors

    var currentMethod: String? { // Exposes current selected signup method to views in a read-only way.
        flow.method // Delegate to shared flow state so the presenter does not duplicate source-of-truth state.
    }

    var canContinueFromIdentifier: Bool { // Derived UI state allows the continue button to reflect whether the current identifier is sufficiently complete.
        guard let method = flow.method else { return false } // Without a chosen method, the identifier screen should never be submittable.

        if method == "phone" { // Phone path should only enable continue when a full 10-digit US number exists.
            return extractPhoneDigits(from: identifierInput).count == 10 // Exactly 10 digits means the current masked input is complete enough to submit.
        }

        if method == "email" { // Email path should only enable continue when the current text passes practical email validation.
            return isValidEmail(identifierInput) // Use the same validation logic as submit-time checks so UI state and submit behavior stay consistent.
        }

        return false // Unsupported or unknown methods must not enable the continue button.
    }

    var canSubmitVerificationCode: Bool { // Verify button should only enable when exactly 6 digits exist and no request is in flight.
        verificationCodeInput.count == 6 && isLoading == false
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

    // MARK: - Live Input Sanitization

    func updateIdentifierInput(_ rawValue: String) { // Called on every identifier field change so invalid characters are rejected immediately at the UI boundary.

        guard let method = flow.method else { // If method is unavailable, keep a safe trimmed fallback so field state remains deterministic.
            identifierInput = rawValue.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental edge whitespace in fallback mode.
            return // Stop because method-specific formatting depends on a known method.
        }

        if method == "phone" { // Phone path must act like a hard input mask.
            let digits = extractPhoneDigits(from: rawValue) // Convert arbitrary typed or pasted input into digit-only content.
            let formatted = formatUSPhoneFromDigits(digits) // Convert the normalized digits into a dashed display string.
            identifierInput = formatted // Update the field with the masked value so letters and extra characters never persist.
            if errorMessage == "Enter a valid 10-digit phone number." { errorMessage = nil } // Clear this specific identifier error as the user continues editing toward a valid phone.
            return // Stop because phone-specific handling is complete.
        }

        if method == "email" { // Email path should keep only simple boundary normalization while the user types.
            identifierInput = rawValue // Boundary input is still untrusted and should be normalized consistently.
                .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so pasted emails behave predictably.
                .lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase email because backend comparisons are case-insensitive.
            if errorMessage == "Enter a valid email address." { errorMessage = nil } // Clear this specific identifier error as the user edits toward a valid email.
            return // Stop because email-specific handling is complete.
        }

        identifierInput = rawValue.trimmingCharacters(in: .whitespacesAndNewlines) // Defensive fallback preserves deterministic behavior for unsupported methods.
    }

    func updateVerificationCodeInput(_ rawValue: String) { // Called on every verification-code field change so letters and overflow are rejected immediately.

        let digitsOnly = rawValue.filter { character in // Verification codes should be numeric-only regardless of keyboard, paste, or hardware input.
            character.isNumber // Keep only digits so letters never appear in the field.
        }

        verificationCodeInput = String(digitsOnly.prefix(6)) // Limit to 6 digits because the current OTP flow expects a six-digit code.
    }

    func updateUsernameInput(_ rawValue: String) { // Called on every username field change so illegal characters and stale messages are handled immediately.

        errorMessage = nil // Clear any stale screen-level error because the user is actively correcting input.
        latestUsernameCheckValue = nil // Invalidate any prior request token because the input has changed and older results must not overwrite new state.

        let sanitized = sanitizeUsername(rawValue) // Normalize the typed username immediately so the UI state stays deterministic and safe.
        usernameInput = sanitized // Publish the sanitized value so the field never stores disallowed characters or oversized content.

        guard sanitized.isEmpty == false else { // Empty username should return the field to a neutral state rather than showing a noisy error immediately.
            usernameStatus = .idle // Neutral empty-state avoids showing an error before the user has actually entered a value.
            return // Stop because further validation depends on non-empty input.
        }

        if let validationMessage = validateUsernameLocally(sanitized) { // Run local validation before any server check so obvious bad input does not hit the network.
            usernameStatus = .invalid(message: validationMessage) // Publish local validation failure so the view can show a red state and message immediately.
            return // Stop because invalid local input should never transition to a checking state.
        }

        usernameStatus = .idle // Input is locally valid, so clear any stale unavailable message and return to a clean pre-check state.
    }

    // MARK: - Method Selection

    func selectMethod(_ rawMethod: String) { // Called by the method screen when the user selects email or phone.

        let sanitizedMethod = sanitizeMethod(rawMethod) // Normalize the method string so only supported values enter the flow state.

        guard sanitizedMethod == "email" || sanitizedMethod == "phone" else { // Defensive guard prevents corrupt flow state from unsupported values.
            errorMessage = "Please choose email or phone." // User-safe message helps recover from invalid UI state without crashing.
            return // Stop because unsupported values should never advance the flow.
        }

        errorMessage = nil // Clear prior errors because the new selection is valid.
        flow.method = sanitizedMethod // Persist selected method to shared flow state because later identifier and verification steps depend on it.
        identifierInput = "" // Reset the shared identifier field whenever the method changes so stale values do not cross between email and phone modes.

        if sanitizedMethod == "email" { // Switching to email should clear conflicting phone data from the draft-in-progress.
            flow.phone = nil // Clear phone because email path should not carry stale phone values into signup start.
        } else { // Switching to phone should clear conflicting email data from the draft-in-progress.
            flow.email = nil // Clear email because phone path should not carry stale email values into signup start.
        }
    }

    func continueFromMethodSelection() { // Called when the user taps continue on the method screen.

        guard let method = flow.method, method == "email" || method == "phone" else { // A valid method must exist before entering the identifier screen.
            errorMessage = "Please choose email or phone." // Keep the UI deterministic and user-safe.
            return // Do not advance without a valid selected method.
        }

        errorMessage = nil // Clear prior errors because the flow can proceed safely.
        flow.next() // Move from .method to .identifier because the next screen collects the chosen identifier.
    }

    // MARK: - Identifier Submission

    func submitIdentifier() async { // Called by the identifier screen when the user submits email or phone.

        errorMessage = nil // Clear stale errors before beginning new validation or networking work.

        guard let birthday = flow.birthday else { // Backend signup start requires birthday, so the flow cannot proceed if that step somehow failed.
            errorMessage = "Birthday is required before continuing." // User-safe message helps recover from inconsistent flow state.
            return // Stop because this screen depends on earlier birthday completion.
        }

        guard let method = flow.method, method == "email" || method == "phone" else { // Backend signup start also requires a valid selected method.
            errorMessage = "Please choose email or phone." // User-safe message helps recover from inconsistent flow state.
            return // Stop because this screen depends on valid method selection.
        }

        let sanitizedIdentifier = sanitizeIdentifier(identifierInput, for: method) // Normalize raw user input according to the selected identifier path.

        if method == "phone" { // Phone path requires a full 10-digit number before continue is allowed.
            guard sanitizedIdentifier.count == 10 else { // Partial numbers like 3 digits should not be submittable.
                errorMessage = "Enter a valid 10-digit phone number." // User-safe validation message guides the user toward the exact requirement.
                return // Stop because the phone number is incomplete or invalid.
            }
        }

        if method == "email" { // Email path requires practical email validation before continue is allowed.
            guard isValidEmail(sanitizedIdentifier) else { // Obvious invalid emails should be blocked client-side before network submission.
                errorMessage = "Enter a valid email address." // User-safe validation message guides the user toward a plausible email shape.
                return // Stop because the email is incomplete or malformed.
            }
        }

        guard sanitizedIdentifier.isEmpty == false else { // Empty identifier should never trigger a backend call.
            errorMessage = method == "email" ? "Email is required." : "Phone number is required." // User-safe field-specific message guides the user.
            return // Stop because there is nothing meaningful to send to the server.
        }

        isLoading = true // Enter loading state so the view can disable controls and prevent duplicate taps.
        defer { isLoading = false } // Ensure loading always ends even if validation, transport, or decoding fails later.

        do { // Wrap async signup-start work so typed failures can be mapped cleanly.
            let response = try await interactor.startSignup( // Delegate business logic and backend communication to the interactor.
                birthday: birthday, // Pass previously collected birthday because backend age gating depends on it.
                method: method, // Pass selected method because backend draft creation depends on it.
                email: method == "email" ? sanitizedIdentifier : nil, // Only send email when the email path is selected so payload matches backend contract.
                phone: method == "phone" ? sanitizedIdentifier : nil // Only send phone when the phone path is selected so payload matches backend contract.
            )

            flow.email = method == "email" ? sanitizedIdentifier : nil // Persist normalized email into shared flow state when relevant for later verification UI.
            flow.phone = method == "phone" ? sanitizedIdentifier : nil // Persist normalized phone into shared flow state when relevant for later verification UI.
            flow.draftId = response.draftId // Store server-authoritative draft id because every later signup endpoint is draft-bound.
            flow.draftToken = response.draftToken // Store server-issued draft token because future resume or guarded transitions may depend on it.
            flow.verificationMethod = response.verificationMethod // Store server-returned verification method because verification UI should reflect backend truth.
            verificationCodeInput = "" // Clear any stale code state before entering the verification screen.

            startResendCooldown(from: 30) // Initial code was just sent, so begin the resend cooldown immediately on entering verify step.
            moveToStep(named: response.nextStep) // Advance flow according to backend next-step metadata rather than guessing client-side.
        } catch { // Any thrown validation, network, or decoding error should surface as user-safe text.
            errorMessage = map(error: error) // Convert typed client or interactor errors into UI-safe messaging.
        }
    }

    // MARK: - Draft Verification Submission

    func submitSignupVerificationCode() async { // Called by the verify-identifier screen when the user submits the signup draft code.

        errorMessage = nil // Clear stale errors before beginning new validation or networking work.

        guard let draftId = flow.draftId else { // Draft-bound verification cannot proceed without the authoritative draft id.
            errorMessage = "This signup draft is missing. Please start again." // User-safe message helps recover from inconsistent flow state.
            return // Stop because the server cannot verify a draft without draft identity.
        }

        guard let verificationMethod = flow.verificationMethod, verificationMethod == "email" || verificationMethod == "phone" else { // Backend verification requires a supported channel type.
            errorMessage = "Verification method is missing. Please start again." // User-safe message helps recover from inconsistent flow state.
            return // Stop because the server cannot verify against an unknown channel bucket.
        }

        let sanitizedCode = verificationCodeInput // Raw user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted verification codes.

        guard sanitizedCode.isEmpty == false else { // Reject empty codes before making a network request.
            errorMessage = "Verification code is required." // User-safe validation message guides the user.
            return // Stop because there is no meaningful code to verify.
        }

        guard sanitizedCode.count == 6 else { // Even if the field somehow drifts, submit should hard-refuse anything other than 6 digits.
            errorMessage = "Enter the 6-digit verification code." // Clear, specific guidance keeps the user on the happy path.
            return // Stop before the network call because incomplete codes are always invalid.
        }

        isLoading = true // Enter loading state so the view can disable controls and prevent duplicate taps.
        defer { isLoading = false } // Ensure loading always ends even if validation, transport, or decoding fails later.

        do { // Wrap async verification work so typed failures can be mapped cleanly.
            let response = try await interactor.verifySignupCode( // Delegate business logic and backend communication to the interactor.
                draftId: draftId, // Pass authoritative draft id because backend verification is draft-bound.
                code: sanitizedCode, // Pass sanitized OTP candidate for backend verification.
                type: verificationMethod // Pass normalized verification channel so backend checks the correct challenge bucket.
            )

            if response.identifierVerified { // Only advance if the backend explicitly confirmed verification success.
                verificationCodeInput = "" // Clear the code field after successful verification so stale codes do not linger in UI state.
                moveToStep(named: response.nextStep) // Advance according to backend next-step metadata rather than guessing client-side.
            } else { // Defensive branch handles unexpected false-success responses without crashing or silently advancing.
                errorMessage = "Verification did not complete. Please try again." // User-safe fallback message keeps the flow deterministic.
            }
        } catch { // Any thrown validation, network, or decoding error should surface as user-safe text.
            errorMessage = map(error: error) // Convert typed client or interactor errors into UI-safe messaging.
        }
    }

    func resendSignupVerificationCode() async { // Called by the verify screen when the user requests a fresh signup verification code.

        errorMessage = nil // Clear stale errors before starting resend work so the UI reflects the latest attempt.

        guard canResendVerificationCode else { return } // Defensive guard prevents accidental duplicate or early resend requests.

        guard let draftId = flow.draftId else { // Resend is draft-bound so a missing draft means the verify flow is invalid.
            errorMessage = "This signup draft is missing. Please start again." // User-safe recovery message for broken flow state.
            return
        }

        guard let verificationMethod = flow.verificationMethod, verificationMethod == "email" || verificationMethod == "phone" else { // Resend needs a real delivery channel.
            errorMessage = "Verification method is missing. Please start again." // User-safe recovery message for broken flow state.
            return
        }

        isResendingCode = true // Enter resend loading state so the button is disabled and UI remains deterministic.
        defer { isResendingCode = false } // Always leave resend loading state when the async call finishes.

        do { // Wrap resend request so failures can be mapped predictably.
            _ = try await interactor.resendSignupVerificationCode( // Delegate resend network or business logic to the interactor.
                draftId: draftId, // Pass authoritative draft identity because resend is draft-scoped.
                type: verificationMethod // Pass the active verification channel so the correct backend challenge bucket is refreshed.
            )

            verificationCodeInput = "" // Clear any partially entered old code because a fresh code has now been issued.
            startResendCooldown(from: 30) // Begin the new 30-second resend cooldown immediately after successful resend.
        } catch { // Failures should surface through the existing user-safe error channel.
            errorMessage = map(error: error) // Surface resend failures through the existing user-safe error mapping.
        }
    }

    func startResendCooldown(from seconds: Int) { // Starts or restarts the one-second resend cooldown timer.
        resendCooldownTimer?.cancel() // Cancel any existing timer first so overlapping timers cannot fight over state.
        resendCooldownRemaining = max(0, seconds) // Seed the countdown with the requested seconds while protecting against negatives.

        guard resendCooldownRemaining > 0 else { return } // No timer is needed when cooldown is already zero.

        resendCooldownTimer = Timer.publish(every: 1, on: .main, in: .common) // Publish one tick per second on the main run loop for UI-safe updates.
            .autoconnect() // Start the timer immediately so the countdown label begins moving without extra ceremony.
            .sink { [weak self] _ in // Consume timer ticks and mutate published cooldown state safely.
                guard let self else { return } // If presenter is gone, simply stop doing work.
                if self.resendCooldownRemaining > 0 { // Only decrement while there is real cooldown remaining.
                    self.resendCooldownRemaining -= 1 // Reduce the countdown by one second per tick.
                }
                if self.resendCooldownRemaining <= 0 { // Once cooldown completes, stop the timer so it does not keep firing forever.
                    self.resendCooldownRemaining = 0 // Clamp final value at zero for stable UI rendering.
                    self.resendCooldownTimer?.cancel() // Cancel the timer because the cooldown window has ended.
                    self.resendCooldownTimer = nil // Release the timer reference so future restarts are clean.
                }
            }
    }

    // MARK: - Username Submission

    func checkUsernameAvailability() async { // Called when the username field reaches a locally valid state and should be checked against the server.

        errorMessage = nil // Clear any stale screen-level error because this is a field-scoped async action.

        guard let draftId = flow.draftId else { // Username availability is draft-bound in the current signup pipeline.
            errorMessage = "This signup draft is missing. Please start again." // User-safe message helps recover from inconsistent state.
            usernameStatus = .idle // Reset field state because no safe availability request can be made.
            return // Stop because the request contract requires a draft id.
        }

        let sanitized = sanitizeUsername(usernameInput) // Re-sanitize current field value defensively before validation and transport.
        usernameInput = sanitized // Re-publish the sanitized value so the UI stays aligned with the request payload.

        guard sanitized.isEmpty == false else { // Empty input should not perform a network request.
            usernameStatus = .idle // Neutral field state is correct when no username exists yet.
            return // Stop because there is nothing meaningful to check.
        }

        if let validationMessage = validateUsernameLocally(sanitized) { // Local validation must reject obviously bad values before network.
            usernameStatus = .invalid(message: validationMessage) // Publish inline local validation failure so the field can render it immediately.
            return // Stop because invalid input should never go to the server.
        }

        latestUsernameCheckValue = sanitized // Store the exact value being checked so stale async responses can be ignored if the user edits mid-flight.
        usernameStatus = .checking // Publish loading state so the view can show the spinner indicator.
        isLoading = true // Use shared loading state so the UI can prevent duplicate taps and submits while the request is running.
        defer { isLoading = false } // Always clear loading when the request finishes, regardless of success or failure.

        do { // Wrap async username availability work so typed failures can be mapped safely.
            let response = try await interactor.checkSignupUsername( // Delegate business logic and backend communication to the interactor boundary.
                draftId: draftId, // Pass authoritative draft id because username reservation is draft-bound.
                username: sanitized // Pass sanitized username so the transport contract stays deterministic.
            )

            guard latestUsernameCheckValue == sanitized else { return } // Ignore stale success responses if the user changed the field while the request was in flight.
            guard usernameInput == sanitized else { return } // Ignore responses that no longer match the currently visible field value.

            if response.isAvailable { // Server-authoritative success means the username is available and reserved for this draft.
                usernameInput = response.normalizedUsername // Store backend-normalized username so the client matches server truth exactly.
                usernameStatus = .available // Publish success state so the view can show the green indicator and clear old errors.
                errorMessage = nil // Clear any stale screen-level error because the field now has a successful server state.
            } else { // Defensive branch handles false availability results even if the current backend prefers throwing server errors.
                usernameStatus = .unavailable(message: "Username is taken") // Publish unavailable state so the field can show the red x and message.
            }
        } catch { // Any thrown validation, network, or server conflict error should surface in user-safe field state.
            guard latestUsernameCheckValue == sanitized else { return } // Ignore stale error responses if the user changed the field while the request was in flight.
            guard usernameInput == sanitized else { return } // Ignore errors that no longer correspond to the current field value.

            if let apiError = error as? APIClientError { // Typed client errors allow more precise mapping into inline username states.
                switch apiError { // Map each typed error into the most appropriate username field state.
                case .server(let status, _): // Server-side rejection for username conflicts or business rules should become inline field messages when possible.
                    if status == 409 { // Conflict should be treated as the standard taken-username case.
                        usernameStatus = .unavailable(message: "Username is taken") // Publish unavailable field state for server conflicts.
                    } else { // Other server errors may still contain business-rule messages that should appear inline.
                        usernameStatus = .invalid(message: map(error: error)) // Keep field state actionable instead of surfacing only a generic screen error.
                    }
                case .invalidInput(let reason): // Local or business boundary invalid input should stay inline on the field.
                    usernameStatus = .invalid(message: reason) // Publish inline invalid state using the provided safe reason.
                default: // Transport, decoding, or unauthorized issues are broader than field-only validation.
                    errorMessage = map(error: error) // Surface broader failures at the screen level so the user understands why the check could not complete.
                    usernameStatus = .idle // Reset field state because no authoritative availability result exists.
                }
            } else { // Unknown errors should fail safely and predictably.
                errorMessage = map(error: error) // Surface unknown failures at the screen level.
                usernameStatus = .idle // Reset the field to a neutral state because no safe availability result exists.
            }
        }
    }

    func submitUsername() async { // Called by the username screen when the user taps continue after the field reaches an available state.

        errorMessage = nil // Clear stale screen-level errors before submit handling begins.

        let sanitized = sanitizeUsername(usernameInput) // Re-sanitize current field value defensively before final submit logic.
        usernameInput = sanitized // Re-publish the sanitized value so visible UI matches the submitted value.

        guard sanitized.isEmpty == false else { // Empty username should not submit.
            usernameStatus = .invalid(message: "Username is required.") // Publish a field-level message so the user knows exactly what to fix.
            return // Stop because there is no meaningful username to continue with.
        }

        if let validationMessage = validateUsernameLocally(sanitized) { // Local validation should still guard final submit even if availability was previously checked.
            usernameStatus = .invalid(message: validationMessage) // Publish field-level invalid state because the current input no longer satisfies local rules.
            return // Stop because invalid input must not continue.
        }

        switch usernameStatus { // Submission should only succeed when the field already has authoritative server approval.
        case .available: break // This is the only state allowed to continue safely.
        case .idle, .checking, .invalid, .unavailable:
            await checkUsernameAvailability() // Re-run the server check if the field is not already in an accepted available state.
            if case .available = usernameStatus { // Only continue if the re-check succeeded and reserved the username successfully.
                break // Safe to proceed to the next signup step.
            } else {
                return // Stop because the username is still not in a usable server-approved state.
            }
        }

        flow.step = .password // Advance to password because username has already been reserved on the server during the availability check.
    }

    // MARK: - Password Input

    func updatePasswordInput(_ rawValue: String) { // Called on every password-field change so local validation and indicator state stay live while typing.

        passwordInput = rawValue // Preserve exactly what the user typed so password entry remains faithful and predictable.
        errorMessage = nil // Clear any stale screen-level submission error because the user is actively correcting input.

        let sanitizedPassword = rawValue.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace only for validation so copied values behave consistently with server policy.

        guard sanitizedPassword.isEmpty == false else { // Empty password should return the field to a neutral state rather than showing a noisy message immediately.
            passwordStatus = .idle // Neutral empty-state avoids showing an error before the user has meaningfully entered a password.
            updateConfirmPasswordStatus() // Confirm-password validity depends on the current password, so recalculate it whenever the password changes.
            return // Stop because deeper validation requires a non-empty value.
        }

        if let validationMessage = validatePasswordLocally(sanitizedPassword) { // Run local password validation so the user gets immediate feedback without a network round trip.
            passwordStatus = .invalid(message: validationMessage) // Publish invalid state so the view can show a red indicator and requirements message.
            updateConfirmPasswordStatus() // Confirm-password validity depends on the current password, so recalculate it whenever the password changes.
            return // Stop because invalid password should not become valid until all rules pass.
        }

        passwordStatus = .valid // Password now satisfies all current client-side rules, so the view can show a green acceptance indicator.
        updateConfirmPasswordStatus() // Confirm-password validity depends on the current password, so recalculate it whenever the password changes.
    }

    func updateConfirmPasswordInput(_ rawValue: String) { // Called on every confirm-password field change so mismatch feedback stays live while typing.

        confirmPasswordInput = rawValue // Preserve exactly what the user typed so confirm-password entry remains faithful and predictable.
        errorMessage = nil // Clear any stale screen-level submission error because the user is actively correcting input.
        updateConfirmPasswordStatus() // Recompute confirm-password state immediately so the view reflects current match status live.
    }

    // MARK: - Helpers

    private func moveToStep(named rawStep: String) { // Converts backend next-step strings into local SignupStep values.

        let sanitizedStep = rawStep // Backend step names are still untrusted input at the decoding boundary and should be normalized before matching.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so comparisons remain deterministic.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so matching is deterministic across devices.

        switch sanitizedStep { // Explicit mapping keeps client or server step-name drift visible and testable.
        case "verify_identifier", "verifyidentifier", "verify-identifier": // Support the backend's expected snake-case name plus defensive variants.
            flow.step = .verifyIdentifier // Move to the draft-bound verification code screen after signup start succeeds.
        case "username": // Current backend should return username after successful identifier verification.
            flow.step = .username // Move to username step when backend explicitly says so.
        case "password": // Defensive mapping for future backend variations.
            flow.step = .password // Move to password step if instructed by backend.
        case "display_name", "displayname", "display-name": // Defensive mapping for future backend variations.
            flow.step = .displayName // Move to display-name step if instructed by backend.
        default: // Unknown next-step values should fail safely instead of crashing or advancing incorrectly.
            flow.step = .verifyIdentifier // Current safest fallback in this unfinished flow is to remain on verification.
        }
    }

    // MARK: - Password Submission

    func submitSignupPassword() async { // Called by the password screen when the user taps continue.

        errorMessage = nil // Clear stale screen-level errors before new validation or networking work begins.

        guard let draftId = flow.draftId else { // Password submission is draft-bound, so the flow cannot proceed without an authoritative draft id.
            errorMessage = "Signup draft is missing. Please restart signup." // User-safe fallback keeps the UI deterministic instead of crashing on corrupt state.
            return // Stop because backend submission cannot succeed without a draft id.
        }

        let sanitizedPassword = passwordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so submit-time behavior matches local validation and server policy.
        let sanitizedConfirm = confirmPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so submit-time match logic stays deterministic.

        if let validationMessage = validatePasswordLocally(sanitizedPassword) { // Re-check password locally at submit time so direct submit calls cannot bypass field-state logic.
            passwordStatus = .invalid(message: validationMessage) // Publish invalid state so the view remains synchronized with submit-time validation.
            return // Stop because invalid password must not hit the network.
        }

        guard sanitizedConfirm == sanitizedPassword else { // Confirm field must exactly match before any request is sent.
            confirmPasswordStatus = .invalid(message: "Passwords do not match") // Publish mismatch state so the view remains synchronized with submit-time validation.
            return // Stop because mismatched passwords must not hit the network.
        }

        isLoading = true // Enter loading state so duplicate submissions are blocked while the request is in flight.
        defer { isLoading = false } // Always leave loading state when the request completes, whether it succeeds or fails.

        do { // Wrap network call in do/catch so typed and generic failures can become user-safe presenter state.

            let response = try await interactor.submitSignupPassword(
                draftId: draftId, // Preserve the authoritative draft identity created earlier in the signup flow.
                password: sanitizedPassword // Submit the sanitized password exactly once through the interactor boundary.
            )

            if response.nextStep == "display_name" { // Current backend contract says successful password submission advances the flow to display-name.
                flow.step = .displayName // Move the shared flow forward to the display-name screen because password is now complete.
            } else { // Defensive fallback handles any unexpected but non-failing next-step response shape.
                errorMessage = "Unexpected signup step returned by server." // Loud but user-safe fallback helps catch contract drift without crashing.
            }

        } catch let clientError as APIClientError { // Typed client errors already reflect known input, server, decoding, or transport categories.

            switch clientError { // Map typed client errors into a user-safe screen-level message.
            case .invalidInput(let reason): errorMessage = reason // Preserve boundary-validation reason because it is already user-safe.
            case .server(_, let reason): errorMessage = reason // Preserve backend reason because the auth service already returns user-safe password-policy text.
            case .transport(let reason): errorMessage = reason // Preserve transport reason so offline or timeout problems are visible to the user.
            case .decoding(let reason): errorMessage = reason // Preserve decode failure reason because it helps detect contract drift during development.
            case .unauthorized(let reason): errorMessage = reason // Preserve unauthorized reason because signup draft expiry or invalidation should still be user-visible.
            }

        } catch { // Generic fallback prevents unknown errors from escaping the presenter into the UI layer.
            errorMessage = "Unable to save password right now. Please try again." // User-safe fallback keeps unexpected failures deterministic.
        }
    }

    func handleRejectedPasswordInput(
        reason: SignupSecureInputField.SecureFieldRejection, // Boundary event tells the presenter whether the field rejected a bad character or a max-length overflow.
        maximumLength: Int // Maximum length is injected from the view policy so the message always matches the active field cap.
    ) { // Called when UIKit blocks invalid password input before it appears in the field.

        guard passwordInput.isEmpty == false else { // Empty field should not keep showing a blocked-input message.
            passwordBoundaryMessage = nil // Clear message immediately when no entered value remains.
            return // Stop because empty input should look neutral.
        }

        switch reason { // Map the boundary event into the correct user-facing transient message.
        case .invalidCharacter:
            passwordBoundaryMessage = "Only letters, numbers, and approved special characters are allowed." // Character-policy rejection should explain exactly which class of input is accepted.
        case .maximumLengthExceeded:
            passwordBoundaryMessage = "Password must be \(maximumLength) characters or fewer." // Length-policy rejection should explain that the user has reached the active hard cap.
        }
    }

    func handleRejectedConfirmPasswordInput(
        reason: SignupSecureInputField.SecureFieldRejection, // Boundary event tells the presenter whether the field rejected a bad character or a max-length overflow.
        maximumLength: Int // Maximum length is injected from the view policy so the message always matches the active field cap.
    ) { // Called when UIKit blocks invalid confirm-password input before it appears in the field.

        guard confirmPasswordInput.isEmpty == false else { // Empty field should not keep showing a blocked-input message.
            confirmPasswordBoundaryMessage = nil // Clear message immediately when no entered value remains.
            return // Stop because empty input should look neutral.
        }

        switch reason { // Map the boundary event into the correct user-facing transient message.
        case .invalidCharacter:
            confirmPasswordBoundaryMessage = "Only letters, numbers, and approved special characters are allowed." // Character-policy rejection should explain exactly which class of input is accepted.
        case .maximumLengthExceeded:
            confirmPasswordBoundaryMessage = "Password must be \(maximumLength) characters or fewer." // Length-policy rejection should explain that the user has reached the active hard cap.
        }
    }

    func clearPasswordInputBoundaryMessageIfNeeded() { // Called after accepted password edits so stale blocked-input messaging disappears as soon as the field becomes valid or empty.
        if passwordInput.isEmpty { // Empty field should never show a blocked-input message.
            passwordBoundaryMessage = nil // Clear immediately for neutral empty-state behavior.
            return // Stop because there is nothing entered anymore.
        }

        if validatePasswordLocally(passwordInput.trimmingCharacters(in: .whitespacesAndNewlines)) == nil { // Fully valid password should not keep showing an old blocked-input warning.
            passwordBoundaryMessage = nil // Clear because the current input is now valid.
        }
    }

    func clearConfirmPasswordInputBoundaryMessageIfNeeded() { // Called after accepted confirm-password edits so stale blocked-input messaging disappears as soon as the field becomes valid or empty.
        if confirmPasswordInput.isEmpty { // Empty field should never show a blocked-input message.
            confirmPasswordBoundaryMessage = nil // Clear immediately for neutral empty-state behavior.
            return // Stop because there is nothing entered anymore.
        }

        let trimmedConfirm = confirmPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim comparison value so empty or valid checks match the rest of presenter behavior.
        let trimmedPassword = passwordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim source password so equality check matches current presenter policy.

        if trimmedConfirm == trimmedPassword, case .valid = passwordStatus { // Matching a valid password means the field is now in a good state.
            confirmPasswordBoundaryMessage = nil // Clear because the current input is now valid.
        }
    }

    private func sanitizeMethod(_ raw: String) -> String { // Centralized method normalization avoids duplicated logic and future inconsistencies.
        raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from picker or button string values.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale for deterministic supported-value matching.
    }

    private func sanitizeIdentifier(_ raw: String, for method: String) -> String { // Centralized identifier sanitation ensures consistent boundary behavior.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted emails or phone numbers.

        if method == "email" { // Email normalization should preserve the semantic email value while lowercasing for deterministic comparisons.
            return trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase email because backend comparisons and uniqueness checks are case-insensitive.
        }

        if method == "phone" { // Phone normalization should reduce user formatting noise before transport.
            return extractPhoneDigits(from: trimmed) // Submit phone to backend as pure digits so transport contract stays clean and predictable.
        }

        return trimmed // Fallback preserves trimmed input if the method somehow falls outside the currently supported set.
    }

    private func sanitizeUsername(_ raw: String) -> String { // Centralized username sanitation ensures the field never stores disallowed characters or oversized values.
        let lowered = raw // Begin with the raw input because every character entering the app must be treated as untrusted.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so copy-paste behaves predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase username to keep client or server uniqueness comparisons deterministic.

        let filtered = lowered.filter { character in // Character-level filtering prevents invalid characters from persisting in the field at all.
            character.isLetter || character.isNumber || character == "_" // Allow only letters, digits, and underscore for a conservative username policy aligned with a typical backend rule set.
        }

        return String(filtered.prefix(30)) // Cap at 30 characters so the UI cannot exceed the current backend maximum length.
    }

    private func validateUsernameLocally(_ value: String) -> String? { // Local username validation prevents obvious invalid values from hitting the network.

        guard value.isEmpty == false else { return "Username is required." } // Empty values should produce a direct actionable message.
        guard value.count >= 3 else { return "Username must be at least 3 characters." } // Mirror backend minimum length so the UI blocks too-short values immediately.
        guard value.count <= 30 else { return "Username must be 30 characters or fewer." } // Mirror backend maximum length so the UI stays aligned with server truth.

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

    private func extractPhoneDigits(from raw: String) -> String { // Converts arbitrary typed or pasted phone input into the exact 10-digit value used by the UI mask and submission pipeline.
        let digitsOnly = raw.filter { character in // Filtering at the character level rejects letters and punctuation before they can affect phone state.
            character.isNumber // Keep only numeric characters because this field accepts digits only.
        }
        return String(digitsOnly.prefix(10)) // Cap at 10 digits because the current slice supports a US 10-digit number only.
    }

    private func formatUSPhoneFromDigits(_ digits: String) -> String { // Converts 0...10 digits into the exact 123-456-7890 visible format.

        let characters = Array(digits) // Array conversion simplifies deterministic segment slicing.

        if characters.isEmpty { // Empty digits should produce an empty visible field so deletion behaves naturally.
            return "" // Clean empty state for a cleared field.
        }

        if characters.count <= 3 { // First segment remains plain digits until the user exceeds three numbers.
            return String(characters) // No dash yet because the first segment is still in progress.
        }

        if characters.count <= 6 { // Second segment begins after the first three digits.
            let firstGroup = String(characters[0..<3]) // First three digits become the first segment.
            let secondGroup = String(characters[3..<characters.count]) // Remaining digits become the middle segment while still in progress.
            return "\(firstGroup)-\(secondGroup)" // Insert the first dash automatically after the third digit.
        }

        let firstGroup = String(characters[0..<3]) // First three digits remain the first segment.
        let secondGroup = String(characters[3..<6]) // Next three digits become the middle segment.
        let thirdGroup = String(characters[6..<characters.count]) // Remaining digits become the final segment.
        return "\(firstGroup)-\(secondGroup)-\(thirdGroup)" // Insert both dashes for the completed US-style phone mask.
    }

    private func isValidEmail(_ value: String) -> Bool { // Practical email validator rejects obvious malformed input while avoiding an overcomplicated RFC parser at the client layer.

        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines) // Normalize edge whitespace before validation.
        guard trimmed.isEmpty == false else { return false } // Empty email must be rejected.

        guard trimmed.count <= 254 else { return false } // Practical maximum email length prevents pathological input.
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

    private func map(error: Error) -> String { // Converts thrown errors into user-safe messages for the UI.

        if let apiError = error as? APIClientError { // Typed API client errors can be mapped more precisely than unknown errors.
            switch apiError { // Keep messaging specific enough to help recovery without leaking technical details.
            case .invalidInput(let reason): return reason // Input errors are already safe and actionable for the user.
            case .transport: return "Network error. Check your connection and try again." // Transport failures should suggest a retry without leaking stack details.
            case .server(_, let reason): return reason // Server reasons are already being treated as user-safe in the current client architecture.
            case .unauthorized: return "This signup step is no longer available. Please start again." // Unauthorized in signup usually means expired or invalid draft state.
            case .decoding: return "App and server are out of sync. Please try again." // Decoding mismatch should surface as a safe contract-drift message.
            }
        }

        return "Unable to continue signup right now. Please try again." // Fallback unknown-error message keeps UI deterministic and safe.
    }

    private func updateConfirmPasswordStatus() { // Centralized helper keeps confirm-password rendering deterministic whenever either related field changes.

        let trimmedConfirm = confirmPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace only for validation so copied values behave consistently.
        let trimmedPassword = passwordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace only for validation so comparison matches submit-time behavior.

        guard trimmedConfirm.isEmpty == false else { // Empty confirm field should remain neutral instead of showing a mismatch too early.
            confirmPasswordStatus = .idle // Neutral empty-state avoids noisy mismatch messaging before the user types into the confirm field.
            return // Stop because equality checks require an entered confirm value.
        }

        guard case .valid = passwordStatus else { // Confirm-password cannot be valid if the original password itself is still invalid.
            confirmPasswordStatus = .invalid(message: "Passwords do not match") // Keep the second field red until the first field is fully acceptable.
            return // Stop because a valid match state is impossible while the primary password is invalid.
        }

        guard trimmedConfirm == trimmedPassword else { // Confirm field must exactly match the current password after the same boundary trimming rules.
            confirmPasswordStatus = .invalid(message: "Passwords do not match") // Publish mismatch state so the view can show a red indicator and inline message.
            return // Stop because equality is required before the flow may continue.
        }

        confirmPasswordStatus = .valid // Confirm field now exactly matches the valid password, so the view can show a green acceptance indicator.
    }

    private func validatePasswordLocally(_ password: String) -> String? { // Centralized local password validation keeps presenter and view behavior consistent.

        guard password.count >= 8 else { // Minimum length should fail locally so the user sees feedback immediately.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Requirements-style message matches the desired password-screen UX.
        }

        guard password.count <= 32 else { // Maximum length should fail locally so oversized values do not proceed to submit and stays aligned with the active password-field cap.
            return "Password is too long." // Separate long-password message keeps overflow cases clearer.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.uppercaseLetters.contains($0) }) else { // At least one uppercase letter is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.lowercaseLetters.contains($0) }) else { // At least one lowercase letter is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.decimalDigits.contains($0) }) else { // At least one digit is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.symbols.contains($0) || CharacterSet.punctuationCharacters.contains($0) }) else { // At least one symbol or punctuation character is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        return nil // Nil means the password satisfies all current local rules and can be shown as accepted.
    }
}
*/
