//
//  EmailVerificationView.swift
//  Muses3
//
//  Created by Kojo  on 3/5/26.
//
//  SwiftUI view responsible for displaying the email verification UI.
//
//  Responsibilities:
//  - Collect user input
//  - Render presenter-owned UI state
//  - Send user intents to the presenter
//

import SwiftUI // Needed for SwiftUI UI rendering.

struct EmailVerificationView: View {

    // MARK: Dependencies

    /// Presenter that owns the presentation state and verification actions.
    ///
    /// We observe it because in SwiftUI the view should render from observable
    /// presentation state rather than be driven through imperative callbacks.
    @ObservedObject private var presenter: EmailVerificationPresenter
    @Environment(\.theme) private var theme

    // MARK: Local UI Input State

    /// Current verification code typed by the user.
    ///
    /// Stored locally because this is transient UI input state, not shared
    /// business state.
    @State private var code: String = ""
    @State private var isCodeFieldFocused: Bool = false

    // MARK: Init

    init(presenter: EmailVerificationPresenter) {
        self.presenter = presenter
    }

    // MARK: View Body

    var body: some View {
        ScreenContainer {
        VStack(spacing: 24) {

            // MARK: Title

            Text("Verify Your Email")
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textPrimary)

            // MARK: Instructions

            Text("Enter the 6-digit verification code sent to your email.")
                .font(theme.typography.micro)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)

            // MARK: Code Field

            BorderlessInputChrome(
                placeholder: "123456",
                textIsEmpty: code.isEmpty,
                isFocused: isCodeFieldFocused
            ) {
                VerificationCodeTextField(
                    text: $code,
                    placeholder: "",
                    onFocusChanged: { isFocused in
                        isCodeFieldFocused = isFocused
                    }
                )
            }
            .padding(.horizontal, 40)

            // MARK: Verify Button

            Button {
                presenter.submitCode(code) // Forward the user intent to the presenter because verification logic must not live in the view.
            } label: {
                if presenter.isLoading {
                    ProgressView() // Reflect presenter loading state so async work is visible to the user.
                } else {
                    Text("Verify")
                        .fontWeight(.semibold)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.colors.accent) // Use theme accent so the button matches the app's color language instead of defaulting to system blue.
            .disabled(presenter.isLoading || code.isEmpty) // Disable invalid or duplicate submits while work is running.

            // MARK: Message

            if let message = presenter.message {
                Text(message)
                    .foregroundColor(theme.colors.destructive)
                    .font(theme.typography.micro)
            }

            // MARK: Success

            if presenter.didVerifySuccessfully {
                Text("Email verified successfully.")
                    .foregroundColor(theme.colors.success)
                    .font(theme.typography.micro)
            }

            // MARK: Challenge Status

            if let verificationExpiresInSeconds = presenter.verificationExpiresInSeconds {
                Text(
                    presenter.isChallengeExpired
                    ? "This verification code expired. Request a new one to continue."
                    : "Code expires in \(verificationExpiresInSeconds)s"
                )
                    .font(theme.typography.micro)
                    .foregroundColor(presenter.isChallengeExpired ? theme.colors.warning : theme.colors.textSecondary)
            }

            // MARK: Resend Section

            if presenter.resendCooldownSecondsRemaining > 0 {
                Text("Resend available in \(presenter.resendCooldownSecondsRemaining)s")
                    .font(theme.typography.micro)
                    .foregroundColor(theme.colors.textSecondary)
            } else {
                Button("Resend Code") {
                    presenter.resendCode() // Forward resend intent to the presenter because resend rules belong outside the view.
                }
                .font(theme.typography.micro)
                .foregroundStyle(theme.colors.accent) // Use theme accent so the link matches the app's color language instead of defaulting to system blue.
                .disabled(presenter.isLoading) // Prevent resend taps during active verification work.
            }
        }
        .padding()
        .onAppear {
            presenter.onScreenEntered()
        }
        } // ScreenContainer
    }
}
