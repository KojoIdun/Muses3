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

import SwiftUI

struct PhoneVerificationView: View {

    // MARK: - Dependencies

    @ObservedObject private var presenter: PhoneVerificationPresenter
    @Environment(\.theme) private var theme

    // MARK: - Local UI Input State

    @State private var code: String = ""
    @State private var isCodeFieldFocused: Bool = false

    // MARK: - Init

    init(presenter: PhoneVerificationPresenter) {
        self.presenter = presenter
    }

    // MARK: - Body

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .center, spacing: 14) {
                    Text("Verify Your Phone")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text("Enter the 6-digit verification code sent to your phone.")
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
                        Text("Phone verified successfully.")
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
