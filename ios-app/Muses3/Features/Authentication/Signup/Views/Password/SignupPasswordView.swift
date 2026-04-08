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
    @State private var focusedRow: PasswordRow?

    private enum PasswordRow {
        case password
        case confirm
    }

    var body: some View {
        ScreenContainer {
            ContentScroll {
                CenteredStack(spacing: 24) {
                    VerticalSection(alignment: .leading, spacing: 14) {
                        Text("Create your password")
                            .font(theme.typography.title)
                            .foregroundStyle(theme.colors.textPrimary)
                            .padding(.top, 100)

                        Text("Your password must meet all requirements before you can continue.")
                            .font(theme.typography.micro)
                            .foregroundStyle(theme.colors.textSecondary)

                        GlassPanel {
                            VStack(alignment: .leading, spacing: 12) {
                                secureRow(
                                    placeholder: "Password",
                                    text: Binding(
                                        get: { presenter.passwordInput },
                                        set: { presenter.updatePasswordInput($0) }
                                    ),
                                    row: .password,
                                    underlineColor: passwordBorderColor,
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
                                        .font(theme.typography.micro)
                                        .foregroundStyle(passwordMessageColor)
                                }

                                secureRow(
                                    placeholder: "Confirm password",
                                    text: Binding(
                                        get: { presenter.confirmPasswordInput },
                                        set: { presenter.updateConfirmPasswordInput($0) }
                                    ),
                                    row: .confirm,
                                    underlineColor: confirmBorderColor,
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
                                        .font(theme.typography.micro)
                                        .foregroundStyle(confirmMessageColor)
                                }

                                if let boundaryMessage = presenter.passwordBoundaryMessage {
                                    Text(boundaryMessage)
                                        .font(theme.typography.micro)
                                        .foregroundStyle(theme.colors.textSecondary)
                                }

                                if let boundaryMessage = presenter.confirmPasswordBoundaryMessage {
                                    Text(boundaryMessage)
                                        .font(theme.typography.micro)
                                        .foregroundStyle(theme.colors.textSecondary)
                                }
                            }
                        }

                        if let errorMessage = presenter.errorMessage {
                            Text(errorMessage)
                                .font(theme.typography.micro)
                                .foregroundStyle(theme.colors.destructive)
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
        row: PasswordRow,
        underlineColor: Color,
        indicatorColor: Color,
        onRejectedInput: @escaping (SignupSecureInputField.SecureFieldRejection) -> Void,
        onAcceptedInput: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            BorderlessInputChrome(
                placeholder: placeholder,
                textIsEmpty: text.wrappedValue.isEmpty,
                isFocused: focusedRow == row,
                activeUnderlineColor: underlineColor,
                inactiveUnderlineColor: underlineColor.opacity(0.7)
            ) {
                SignupSecureInputField(
                    text: text,
                    placeholder: "",
                    allowedCharacterSet: allowedPasswordCharacters,
                    maximumLength: maximumPasswordLength,
                    enableCredentialAutofill: AppConfig.enableCredentialAutofillForAuthFields,
                    onRejectedInput: onRejectedInput,
                    onAcceptedInput: onAcceptedInput,
                    onFocusChanged: { isFocused in
                        if isFocused {
                            focusedRow = row
                        } else if focusedRow == row {
                            focusedRow = nil
                        }
                    }
                )
            }

            Circle()
                .fill(indicatorColor)
                .frame(width: 12, height: 12)
                .accessibilityHidden(true)
        }
    }

    private var passwordIndicatorColor: Color {
        switch presenter.passwordStatus {
        case .idle: return theme.colors.textMuted
        case .invalid: return theme.colors.destructive
        case .valid: return theme.colors.success
        }
    }

    private var confirmIndicatorColor: Color {
        switch presenter.confirmPasswordStatus {
        case .idle: return theme.colors.textMuted
        case .invalid: return theme.colors.destructive
        case .valid: return theme.colors.success
        }
    }

    private var passwordBorderColor: Color {
        switch presenter.passwordStatus {
        case .idle: return theme.colors.dividerSubtle
        case .invalid: return theme.colors.destructive
        case .valid: return theme.colors.success
        }
    }

    private var confirmBorderColor: Color {
        switch presenter.confirmPasswordStatus {
        case .idle: return theme.colors.dividerSubtle
        case .invalid: return theme.colors.destructive
        case .valid: return theme.colors.success
        }
    }

    private var passwordMessageColor: Color {
        switch presenter.passwordStatus {
        case .valid: return theme.colors.textSecondary
        case .idle, .invalid: return theme.colors.destructive
        }
    }

    private var confirmMessageColor: Color {
        switch presenter.confirmPasswordStatus {
        case .valid: return theme.colors.textSecondary
        case .idle, .invalid: return theme.colors.destructive
        }
    }

    private let maximumPasswordLength: Int = SignupInputPolicy.maximumPasswordLength

    private let allowedPasswordCharacters: CharacterSet = {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "!@#$%^&*()-_=+[]?~|")
        return allowed
    }()
}
