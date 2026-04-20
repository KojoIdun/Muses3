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

import SwiftUI

struct EmailVerificationView: View {

    // MARK: Dependencies

    @ObservedObject private var presenter: EmailVerificationPresenter
    @Environment(\.theme) private var theme

    // MARK: Local UI Input State

    @State private var code: String = ""
    @State private var isCodeFieldFocused: Bool = false

    // MARK: Init

    init(presenter: EmailVerificationPresenter) {
        self.presenter = presenter
    }

    // MARK: View Body

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .center, spacing: 14) {
                    Text("Verify Your Email")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text("Enter the 6-digit verification code sent to your email.")
                        .font(theme.typography.micro)
                        .foregroundStyle(theme.colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    GlassPanel {
                        BorderlessInputChrome(
                            placeholder: "Enter code",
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
                    }

                    if let message = presenter.message {
                        Text(message)
                            .foregroundColor(theme.colors.destructive)
                            .font(theme.typography.micro)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    if presenter.didVerifySuccessfully {
                        Text("Email verified successfully.")
                            .foregroundColor(theme.colors.success)
                            .font(theme.typography.micro)
                    }

                    if let verificationExpiresInSeconds = presenter.verificationExpiresInSeconds {
                        Text(
                            presenter.isChallengeExpired
                            ? "This verification code expired. Request a new one to continue."
                            : "Code expires in \(verificationExpiresInSeconds)s"
                        )
                        .font(theme.typography.micro)
                        .foregroundColor(presenter.isChallengeExpired ? theme.colors.warning : theme.colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    }
                }

                HStack(spacing: 12) {
                    GlassButton(
                        title: resendButtonTitle,
                        role: .secondary,
                        isEnabled: presenter.resendCooldownSecondsRemaining == 0 && !presenter.isLoading
                    ) {
                        presenter.resendCode()
                    }
                    .frame(maxWidth: .infinity)

                    Button {
                        presenter.submitCode(code)
                    } label: {
                        if presenter.isLoading {
                            ProgressView()
                        } else {
                            Text("Verify")
                                .font(theme.typography.button)
                                .fontWeight(.semibold)
                                .foregroundStyle(theme.colors.textPrimary)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(presenter.isLoading || code.isEmpty)
                    .opacity(presenter.isLoading || code.isEmpty ? 0.4 : 1)
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: 420)
            }
        }
        .onAppear {
            presenter.onScreenEntered()
        }
    }

    private var resendButtonTitle: String {
        if presenter.resendCooldownSecondsRemaining > 0 {
            return "Resend Code in \(presenter.resendCooldownSecondsRemaining)s"
        }
        return "Resend Code"
    }
}
