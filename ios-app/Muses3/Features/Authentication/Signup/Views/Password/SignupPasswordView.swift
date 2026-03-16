//
//  SignupPasswordView.swift
//  Muses
//
//  Created by Kojo Idun on 3/10/26.
//

import SwiftUI

struct SignupPasswordView: View {

    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    var body: some View {
        ScreenContainer {
            ContentScroll {
                CenteredStack(spacing: 24) {
                    VerticalSection(alignment: .leading, spacing: 14) {
                        Text("Create your password")
                            .font(theme.typography.title)

                        Text("Your password must meet all requirements before you can continue.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        GlassPanel {
                            VStack(alignment: .leading, spacing: 12) {
                                secureRow(
                                    placeholder: "Password",
                                    text: Binding(
                                        get: { presenter.passwordInput },
                                        set: { presenter.updatePasswordInput($0) }
                                    ),
                                    borderColor: passwordBorderColor,
                                    indicatorColor: passwordIndicatorColor,
                                    onRejectedInput: { reason in
                                        presenter.handleRejectedPasswordInput(
                                            reason: reason,
                                            maximumLength: maximumPasswordLength
                                        )
                                    },
                                    onAcceptedInput: {
                                        presenter.clearPasswordInputBoundaryMessageIfNeeded()
                                    }
                                )

                                if let passwordMessage = presenter.passwordRequirementsMessage {
                                    Text(passwordMessage)
                                        .font(.footnote)
                                        .foregroundStyle(passwordMessageColor)
                                }

                                secureRow(
                                    placeholder: "Confirm password",
                                    text: Binding(
                                        get: { presenter.confirmPasswordInput },
                                        set: { presenter.updateConfirmPasswordInput($0) }
                                    ),
                                    borderColor: confirmBorderColor,
                                    indicatorColor: confirmIndicatorColor,
                                    onRejectedInput: { reason in
                                        presenter.handleRejectedConfirmPasswordInput(
                                            reason: reason,
                                            maximumLength: maximumPasswordLength
                                        )
                                    },
                                    onAcceptedInput: {
                                        presenter.clearConfirmPasswordInputBoundaryMessageIfNeeded()
                                    }
                                )

                                if let confirmPasswordMessage = presenter.confirmPasswordMessage {
                                    Text(confirmPasswordMessage)
                                        .font(.footnote)
                                        .foregroundStyle(confirmMessageColor)
                                }

                                if let boundaryMessage = presenter.passwordBoundaryMessage {
                                    Text(boundaryMessage)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }

                                if let boundaryMessage = presenter.confirmPasswordBoundaryMessage {
                                    Text(boundaryMessage)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        if let errorMessage = presenter.errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(theme.colors.error)
                        }
                    }

                    GlassButton(
                        title: "Continue",
                        role: .primary,
                        isLoading: presenter.isLoading,
                        isEnabled: presenter.canContinueFromPassword
                    ) {
                        Task {
                            await presenter.submitSignupPassword()
                        }
                    }
                }
            }
        }
    }

    private func secureRow(
        placeholder: String,
        text: Binding<String>,
        borderColor: Color,
        indicatorColor: Color,
        onRejectedInput: @escaping (SignupSecureInputField.SecureFieldRejection) -> Void,
        onAcceptedInput: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            SignupSecureInputField(
                text: text,
                placeholder: placeholder,
                allowedCharacterSet: allowedPasswordCharacters,
                maximumLength: maximumPasswordLength,
                enableCredentialAutofill: AppConfig.enableCredentialAutofillForAuthFields,
                onRejectedInput: onRejectedInput,
                onAcceptedInput: onAcceptedInput
            )
            .frame(maxWidth: .infinity)
            .frame(height: 24)
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(theme.colors.tagUnselectedFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: 1)
            )

            Circle()
                .fill(indicatorColor)
                .frame(width: 12, height: 12)
                .accessibilityHidden(true)
        }
    }

    private var passwordIndicatorColor: Color {
        switch presenter.passwordStatus {
        case .idle: return .gray
        case .invalid: return .red
        case .valid: return .green
        }
    }

    private var confirmIndicatorColor: Color {
        switch presenter.confirmPasswordStatus {
        case .idle: return .gray
        case .invalid: return .red
        case .valid: return .green
        }
    }

    private var passwordBorderColor: Color {
        switch presenter.passwordStatus {
        case .idle: return theme.colors.tagStroke
        case .invalid: return .red
        case .valid: return .green
        }
    }

    private var confirmBorderColor: Color {
        switch presenter.confirmPasswordStatus {
        case .idle: return theme.colors.tagStroke
        case .invalid: return .red
        case .valid: return .green
        }
    }

    private var passwordMessageColor: Color {
        switch presenter.passwordStatus {
        case .valid: return .secondary
        case .idle, .invalid: return theme.colors.error
        }
    }

    private var confirmMessageColor: Color {
        switch presenter.confirmPasswordStatus {
        case .valid: return .secondary
        case .idle, .invalid: return theme.colors.error
        }
    }

    private let maximumPasswordLength: Int = SignupInputPolicy.maximumPasswordLength

    private let allowedPasswordCharacters: CharacterSet = {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "!@#$%^&*()-_=+[]?~|")
        return allowed
    }()
}
