//
//  SignupVerifyIdentifierView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import SwiftUI

struct SignupVerifyIdentifierView: View {

    @EnvironmentObject private var flow: SignupFlowState
    @EnvironmentObject private var presenter: SignupPresenter

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .center, spacing: 14) {
                    Text(titleText)
                        .font(.title2)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)

                    Text(helperText)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    GlassPanel {
                        VerificationCodeTextField(
                            text: Binding(
                                get: { presenter.verificationCodeInput },
                                set: { presenter.updateVerificationCodeInput($0) }
                            ),
                            placeholder: "Enter code"
                        )
                        .frame(height: 22)
                        .padding(12)
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))
                        .disabled(presenter.isLoading || presenter.isResendingCode)
                    }

                    if let errorMessage = presenter.errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    if let verificationExpiresRemaining = presenter.verificationExpiresRemaining {
                        Text(
                            presenter.isVerificationChallengeExpired
                            ? "This verification code expired. Request a new code to continue."
                            : "Code expires in \(verificationExpiresRemaining)s"
                        )
                            .font(.footnote)
                            .foregroundStyle(presenter.isVerificationChallengeExpired ? .orange : .secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                }

                HStack(spacing: 12) {
                    
                    GlassButton(
                        title: presenter.resendButtonTitle,
                        role: .secondary,
                        isLoading: presenter.isResendingCode,
                        isEnabled: presenter.canResendVerificationCode
                    ) {
                        Task {
                            await presenter.resendSignupVerificationCode()
                        }
                    }
                    .frame(maxWidth: .infinity)
                     
                    GlassButton(
                        title: presenter.isLoading ? "Verifying..." : "Verify",
                        role: .primary,
                        isLoading: presenter.isLoading,
                        isEnabled: presenter.canSubmitVerificationCode
                    ) {
                        Task {
                            await presenter.submitSignupVerificationCode()
                        }
                    }
                    .frame(maxWidth: .infinity)

                }
                .frame(maxWidth: 420)
            }
        }
        .onAppear {
            presenter.errorMessage = nil
            presenter.updateVerificationCodeInput(presenter.verificationCodeInput)
            if flow.verificationResendAvailableAt != nil || flow.verificationChallengeExpiresAt != nil {
                presenter.startVerificationTimingCountdown()
            }
        }
    }

    private var titleText: String {
        if flow.verificationMethod == "phone" {
            return "Verify your phone number"
        }
        return "Verify your email"
    }

    private var helperText: String {
        if flow.verificationMethod == "phone" {
            if let phone = flow.phone, phone.isEmpty == false {
                return "Enter the code sent to \(phone)."
            }
            return "Enter the code sent to your phone."
        }

        if let email = flow.email, email.isEmpty == false {
            return "Enter the code sent to \(email)."
        }

        return "Enter the code sent to your email."
    }
}
