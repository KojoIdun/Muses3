//
//  SignupVerifyIdentifierView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//
//  Signup draft identifier verification screen.
//
//  Responsibilities:
//  - collect the verification code entered by the user
//  - display the active verification destination context
//  - call the shared signup presenter for draft-bound verification
//  - render loading and error state coming from the presenter
//  - render resend-code UI with a configured resend-cooldown cooldown
//
//  Important:
//  - this view does not talk to the API client directly
//  - this view does not decide navigation itself
//  - this view only reflects presenter + flow state
//

import SwiftUI // Needed because this file defines a SwiftUI signup step view.

struct SignupVerifyIdentifierView: View { // View responsible for collecting and submitting the signup draft verification code.

    @EnvironmentObject private var flow: SignupFlowState // Shared flow state provides the active draft id and verification method context.
    @EnvironmentObject private var presenter: SignupPresenter // Shared presenter owns verification submission logic, resend logic, and loading/error state.

    var body: some View { // Main verification step UI.

        VStack(spacing: 24) { // Vertical layout keeps title, helper text, field, error, resend action, and button visually separated.

            Spacer() // Pushes content toward the center on taller screens for better visual balance.

            Text(titleText) // Screen title adapts to the active verification method so the user knows what they are confirming.
                .font(.title2) // Prominent but secondary to app-level headings.
                .fontWeight(.semibold) // Emphasizes the current task because verification is the primary action on this screen.
                .multilineTextAlignment(.center) // Keeps wrapped text visually tidy on narrower devices.

            Text(helperText) // Helper copy reminds the user which destination is being verified.
                .font(.body) // Standard body text keeps the instructions readable.
                .foregroundStyle(.secondary) // Secondary styling reduces visual competition with the primary title.
                .multilineTextAlignment(.center) // Center alignment keeps wrapped helper copy visually balanced.
                .padding(.horizontal) // Horizontal padding prevents helper text from touching screen edges.

            VerificationCodeTextField( // UIKit-backed field blocks letters and overflow before they ever appear.
                text: Binding( // Keep presenter as the single source of truth for verification code state.
                    get: { presenter.verificationCodeInput }, // Read current presenter-owned code state.
                    set: { newValue in // Every accepted edit still flows through presenter sanitization as a backup layer.
                        presenter.updateVerificationCodeInput(newValue) // Presenter remains the final safety boundary even though UIKit now blocks invalid input first.
                    }
                ),
                placeholder: "Enter code" // Preserve the existing placeholder text.
            )
            .frame(height: 44) // Give the UIKit text field a stable tap target and visible layout height.
            .padding(12) // Comfortable internal spacing keeps the code field readable and easy to interact with.
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1)) // Preserve the same bordered field appearance as before.
            .padding(.horizontal) // Preserve horizontal inset from the surrounding screen edges.
            .disabled(presenter.isLoading || presenter.isResendingCode) // Keep existing disabled behavior during verify/resend requests.

            if let errorMessage = presenter.errorMessage { // Only show an error label when presenter has user-safe text to display.
                Text(errorMessage) // Displays validation or server error returned by the presenter.
                    .font(.footnote) // Smaller text keeps errors visible without overpowering primary content.
                    .foregroundStyle(.red) // Red provides conventional error styling and fast recognition.
                    .multilineTextAlignment(.center) // Center alignment keeps wrapped error text visually tidy.
                    .padding(.horizontal) // Horizontal inset prevents wrapped text from hugging screen edges.
            }

            Button { // Verify button submits the current code through the shared presenter.
                Task { // Async boundary is required because verification performs a network request.
                    await presenter.submitSignupVerificationCode() // Presenter owns validation, network delegation, and next-step updates.
                }
            } label: {
                HStack(spacing: 10) { // Horizontal layout allows spinner and label to coexist cleanly.
                    if presenter.isLoading { // Only show a spinner while verification request is in flight.
                        ProgressView() // Native progress indicator communicates work in progress.
                    }
                    Text(presenter.isLoading ? "Verifying..." : "Verify") // Button label reflects current loading state for clearer UX.
                        .bold() // Bold text emphasizes the primary action.
                }
                .frame(maxWidth: .infinity) // Full-width button provides a strong primary action affordance.
                .padding() // Comfortable tap target improves usability.
                .background(presenter.canSubmitVerificationCode ? Color.black : Color.gray.opacity(0.6)) // Disabled styling makes incomplete-code state obvious.
                .foregroundStyle(.white) // White text ensures contrast against the button background.
                .cornerRadius(10) // Rounded corners visually match the rest of the signup flow styling.
            }
            .padding(.horizontal) // Horizontal inset prevents the button from touching screen edges.
            .disabled(presenter.canSubmitVerificationCode == false) // Prevent submit until exactly 6 digits are present and no verify call is in flight.

            Button { // Secondary action requests a fresh code after cooldown completes.
                Task { // Async boundary is required because resend performs a network request.
                    await presenter.resendSignupVerificationCode() // Presenter owns resend validation, cooldown management, and error handling.
                }
            } label: {
                HStack(spacing: 8) { // Horizontal layout allows resend spinner and label to coexist cleanly.
                    if presenter.isResendingCode { // Only show a spinner while resend request is in flight.
                        ProgressView() // Native progress indicator communicates resend work in progress.
                    }
                    Text(presenter.resendButtonTitle) // Button text doubles as cooldown text so no separate resend-timer label is required.
                        .font(.footnote.weight(.semibold)) // Slight emphasis keeps the secondary action readable without competing with Verify.
                }
                .foregroundStyle(presenter.canResendVerificationCode ? .primary : .secondary) // Disabled styling communicates cooldown state clearly.
            }
            .disabled(presenter.canResendVerificationCode == false) // Prevent resending while cooldown is active or request is in flight.

            Spacer() // Balances the layout vertically on taller screens.
        }
        .padding() // Adds outer spacing around the entire verification step.
        .onAppear { // Keep verification field state deterministic whenever this screen appears.
            presenter.errorMessage = nil // Clear stale error state so previous failures do not incorrectly persist after navigation changes.
            presenter.updateVerificationCodeInput(presenter.verificationCodeInput) // Re-sanitize any existing code state so pasted or stale invalid characters are removed.
            if presenter.resendCooldownRemaining == 0 { // Only seed cooldown on first appearance when no active countdown already exists.
                presenter.startResendCooldown(from: Int(VerificationInputPolicy.resendCooldownSeconds)) // Verify screen begins with the configured resend cooldown because the initial code was just sent.
            }
        }
    }

    // MARK: - Derived UI

    private var titleText: String { // Derived title keeps the UI aligned with the active verification channel.
        if flow.verificationMethod == "phone" { // Phone path should explicitly tell the user they are verifying a phone number.
            return "Verify your phone number" // Clear phone-specific title reduces ambiguity during the verification step.
        }
        return "Verify your email" // Email is the default fallback because email and phone are the only supported verification paths.
    }

    private var helperText: String { // Derived helper text keeps the user oriented about which value they are verifying.
        if flow.verificationMethod == "phone" { // Phone path should show the currently stored phone when available.
            if let phone = flow.phone, phone.isEmpty == false { // Only include phone value if one exists in shared flow state.
                return "Enter the code sent to \(phone)." // Current flow state value helps the user confirm the expected destination.
            }
            return "Enter the code sent to your phone." // Fallback helper avoids empty or broken destination copy when phone is absent.
        }

        if let email = flow.email, email.isEmpty == false { // Email path should show the currently stored email when available.
            return "Enter the code sent to \(email)." // Current flow state value helps the user confirm the expected destination.
        }

        return "Enter the code sent to your email." // Fallback helper avoids empty or broken destination copy when email is absent.
    }
}
