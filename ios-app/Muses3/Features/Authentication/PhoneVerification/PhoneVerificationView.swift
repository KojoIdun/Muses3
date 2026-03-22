//
//  PhoneVerificationView.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  SwiftUI view responsible for displaying the phone verification UI.
//
//  Responsibilities:
//  - Collect user input
//  - Render presenter-owned UI state
//  - Send user intents to the presenter
//

import SwiftUI // Needed for SwiftUI view rendering, state storage, and controls.

struct PhoneVerificationView: View { // SwiftUI screen for the phone verification step.

    // MARK: - Dependencies

    /// Presenter that owns the presentation state and user actions.
    ///
    /// We observe it because SwiftUI views should render from observable
    /// presentation state instead of acting like imperative callback targets.
    @ObservedObject private var presenter: PhoneVerificationPresenter

    // MARK: - Local UI Input State

    /// Local text field state for the entered OTP code.
    ///
    /// This stays local because it is transient user input,
    /// not shared application state.
    @State private var code: String = ""

    // MARK: - Init

    init(presenter: PhoneVerificationPresenter) { // Inject the concrete observable presenter built by the assembly.
        self.presenter = presenter // Store the presenter because all user actions and rendered state flow through it.
    }

    // MARK: - Body

    var body: some View { // Declarative SwiftUI body describing the phone verification screen.
        VStack(spacing: 24) { // Vertical layout keeps the flow simple and aligned with the matching email verification screen.

            Text("Verify Your Phone") // Title communicates the purpose of this step clearly.
                .font(.title) // Larger title improves immediate recognizability.
                .fontWeight(.bold) // Bold styling strengthens visual hierarchy.

            Text("Enter the 6-digit verification code sent to your phone.") // Instruction copy explains the exact next action.
                .font(.subheadline) // Slightly smaller font keeps this secondary to the title.
                .foregroundColor(.secondary) // Secondary color visually separates helper text from primary actions.
                .multilineTextAlignment(.center) // Center alignment keeps the auth-screen layout visually simple.

            TextField("123456", text: $code) // Field captures the OTP value from the user.
                .keyboardType(.numberPad) // Numeric keyboard reduces friction because OTP codes are digit-based.
                .textFieldStyle(.roundedBorder) // Rounded border matches the simple auth UI style used elsewhere.
                .multilineTextAlignment(.center) // Centered text is easier to scan for short OTP values.
                .font(.title2) // Larger text improves readability while entering codes.
                .padding(.horizontal, 40) // Horizontal padding prevents the field from stretching too wide.

            Button { // Primary verification action.
                presenter.submitCode(code) // Forward raw user intent to the presenter so validation/business work stays out of the view.
            } label: {
                if presenter.isLoading { // Presenter-owned loading state controls the button presentation.
                    ProgressView() // Spinner shows that verification is in progress.
                } else {
                    Text("Verify") // Default action label when no async work is running.
                        .fontWeight(.semibold) // Slight emphasis makes the primary action easier to spot.
                }
            }
            .buttonStyle(.borderedProminent) // Prominent style matches the rest of the auth UI.
            .disabled(presenter.isLoading || code.isEmpty) // Prevent duplicate submits and empty submits.

            if let message = presenter.message { // Show presenter-owned status/error text when present.
                Text(message) // Render the latest user-facing message from the presenter.
                    .foregroundColor(.red) // Current presenter contract uses one message channel, so keep styling consistent for now.
                    .font(.footnote) // Smaller message size keeps it secondary to the main controls.
            }

            if presenter.didVerifySuccessfully { // Explicit success state is better than silently clearing errors/loading.
                Text("Phone verified successfully.") // Show a clear confirmation to the user.
                    .foregroundColor(.green) // Green styling distinguishes success from error/status feedback.
                    .font(.footnote) // Smaller size keeps the layout compact.
            }

            if let verificationExpiresInSeconds = presenter.verificationExpiresInSeconds { // Show server-authored code lifetime when available.
                Text(
                    presenter.isChallengeExpired
                    ? "This verification code expired. Request a new one to continue."
                    : "Code expires in \(verificationExpiresInSeconds)s"
                )
                    .font(.footnote) // Helper-text size is appropriate for expiry messaging.
                    .foregroundColor(presenter.isChallengeExpired ? .orange : .secondary) // Expired state is elevated slightly above neutral helper copy.
            }

            if presenter.resendCooldownSecondsRemaining > 0 { // Show countdown while resend is blocked by cooldown.
                Text("Resend available in \(presenter.resendCooldownSecondsRemaining)s") // Explain why resend is temporarily unavailable.
                    .font(.footnote) // Helper-text size is appropriate for cooldown messaging.
                    .foregroundColor(.secondary) // Secondary styling keeps this informative but not dominant.
            } else {
                Button("Resend Code") { // Secondary resend action.
                    presenter.resendCode() // Delegate resend behavior to the presenter so the view remains passive.
                }
                .font(.footnote) // Smaller font reflects the lower action priority.
                .disabled(presenter.isLoading) // Prevent resend while a verification request is currently active.
            }
        }
        .padding() // Outer padding keeps content comfortably spaced from the screen edges.
        .onAppear {
            presenter.onScreenEntered()
        }
    }
}
