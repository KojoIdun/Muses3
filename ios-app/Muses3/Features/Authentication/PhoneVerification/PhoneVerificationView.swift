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
    @Environment(\.theme) private var theme

    // MARK: - Local UI Input State

    /// Local text field state for the entered OTP code.
    ///
    /// This stays local because it is transient user input,
    /// not shared application state.
    @State private var code: String = ""
    @State private var isCodeFieldFocused: Bool = false

    // MARK: - Init

    init(presenter: PhoneVerificationPresenter) { // Inject the concrete observable presenter built by the assembly.
        self.presenter = presenter // Store the presenter because all user actions and rendered state flow through it.
    }

    // MARK: - Body

    var body: some View { // Declarative SwiftUI body describing the phone verification screen.
        ScreenContainer {
        VStack(spacing: 24) { // Vertical layout keeps the flow simple and aligned with the matching email verification screen.

            Text("Verify Your Phone") // Title communicates the purpose of this step clearly.
                .font(theme.typography.title) // Borderless title token.
                .foregroundStyle(theme.colors.textPrimary) // High-contrast text on canvas background.

            Text("Enter the 6-digit verification code sent to your phone.") // Instruction copy explains the exact next action.
                .font(theme.typography.micro) // Borderless micro token.
                .foregroundStyle(theme.colors.textSecondary) // Semantic secondary text color.
                .multilineTextAlignment(.center) // Center alignment keeps the auth-screen layout visually simple.

            BorderlessInputChrome(
                placeholder: "123456",
                textIsEmpty: code.isEmpty,
                isFocused: isCodeFieldFocused
            ) {
                VerificationCodeTextField( // UIKit-backed field gives left-aligned cursor, explicit black text, and digit-only enforcement.
                    text: $code,
                    placeholder: "",
                    onFocusChanged: { isFocused in
                        isCodeFieldFocused = isFocused
                    }
                )
            }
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
            .tint(theme.colors.accent) // Use theme accent so the button matches the app's color language instead of defaulting to system blue.
            .disabled(presenter.isLoading || code.isEmpty) // Prevent duplicate submits and empty submits.

            if let message = presenter.message { // Show presenter-owned status/error text when present.
                Text(message) // Render the latest user-facing message from the presenter.
                    .foregroundColor(theme.colors.destructive) // Semantic destructive color.
                    .font(theme.typography.micro) // Borderless micro token.
            }

            if presenter.didVerifySuccessfully { // Explicit success state is better than silently clearing errors/loading.
                Text("Phone verified successfully.") // Show a clear confirmation to the user.
                    .foregroundColor(theme.colors.success) // Semantic success color.
                    .font(theme.typography.micro) // Borderless micro token.
            }

            if let verificationExpiresInSeconds = presenter.verificationExpiresInSeconds { // Show server-authored code lifetime when available.
                Text(
                    presenter.isChallengeExpired
                    ? "This verification code expired. Request a new one to continue."
                    : "Code expires in \(verificationExpiresInSeconds)s"
                )
                    .font(theme.typography.micro) // Borderless micro token.
                    .foregroundColor(presenter.isChallengeExpired ? theme.colors.warning : theme.colors.textSecondary) // Semantic warning/secondary.
            }

            if presenter.resendCooldownSecondsRemaining > 0 { // Show countdown while resend is blocked by cooldown.
                Text("Resend available in \(presenter.resendCooldownSecondsRemaining)s") // Explain why resend is temporarily unavailable.
                    .font(theme.typography.micro) // Borderless micro token.
                    .foregroundColor(theme.colors.textSecondary) // Semantic secondary text.
            } else {
                Button("Resend Code") { // Secondary resend action.
                    presenter.resendCode() // Delegate resend behavior to the presenter so the view remains passive.
                }
                .font(theme.typography.micro) // Borderless micro token.
                .foregroundStyle(theme.colors.accent) // Use theme accent so the link matches the app's color language instead of defaulting to system blue.
                .disabled(presenter.isLoading) // Prevent resend while a verification request is currently active.
            }
        }
        .padding() // Outer padding keeps content comfortably spaced from the screen edges.
        .onAppear {
            presenter.onScreenEntered()
        }
        } // ScreenContainer
    }
}
