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

    // MARK: - Dependencies

    private let interactor: SignupInteracting // Interactor performs business logic and backend communication for signup start and verification.
    private let flow: SignupFlowState // Shared flow state stores cross-screen signup progress and draft identity.
    private let router: any Routing // Router is injected now so future flow exits or safe reroutes can be centralized without rewriting this type.

    // MARK: - Published UI State

    @Published var identifierInput: String // Shared identifier field state used by the identifier entry screen.
    @Published var verificationCodeInput: String // Shared verification code field state used by the verify-identifier screen.
    @Published private(set) var isLoading: Bool // Loading state prevents duplicate submissions while a request is in flight.
    @Published var errorMessage: String? // User-safe error state shown by signup step views when validation or networking fails.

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
        self.isLoading = false // No request is in flight initially.
        self.errorMessage = nil // No error should be shown initially.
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

            moveToStep(named: response.nextStep) // Advance flow according to backend next-step metadata rather than guessing client-side.
        } catch { // Any thrown validation, network, or decoding error should surface as user-safe text.
            errorMessage = map(error: error) // Convert typed client/interactor errors into UI-safe messaging.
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
            errorMessage = map(error: error) // Convert typed client/interactor errors into UI-safe messaging.
        }
    }

    // MARK: - Helpers

    private func moveToStep(named rawStep: String) { // Converts backend next-step strings into local SignupStep values.

        let sanitizedStep = rawStep // Backend step names are still untrusted input at the decoding boundary and should be normalized before matching.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so comparisons remain deterministic.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so matching is deterministic across devices.

        switch sanitizedStep { // Explicit mapping keeps client/server step-name drift visible and testable.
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

    private func sanitizeMethod(_ raw: String) -> String { // Centralized method normalization avoids duplicated logic and future inconsistencies.
        raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from picker/button string values.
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

        let parts = trimmed.split(separator: "@", omittingEmptySubsequences: false) // Split around @ to enforce exactly one local/domain separator.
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
}
