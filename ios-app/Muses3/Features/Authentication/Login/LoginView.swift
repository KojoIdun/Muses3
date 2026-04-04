//
//  LoginView.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//
//  VIPER View for Login.
//  Responsibilities:
//  - Render UI based on Presenter state
//  - Forward user events to Presenter
//  - Never perform business logic and never touch networking/session directly
//

import SwiftUI // Required for building the view layer.
import UIKit // Needed for keyboard dismissal via first-responder resignation.

// MARK: - LoginView

struct LoginView: View { // SwiftUI View that renders the login screen.

    // MARK: - Presenter

    @StateObject private var presenter: LoginPresenter // StateObject keeps presenter alive across view updates.
    @Environment(\.theme) private var theme

    // MARK: - Init

    init(presenter: LoginPresenter) { // We accept a concrete presenter because Assembly constructs it.
        _presenter = StateObject(wrappedValue: presenter) // StateObject must be initialized this way when injected.
    }

    // MARK: - Body

    var body: some View { // Main view tree.
        ScreenContainer {
            CenteredStack(spacing: 16) {

                Text("Welcome back") // Screen title.
                    .font(theme.typography.display) // Borderless display token.
                    .foregroundStyle(theme.colors.textPrimary)

                Text("Log in with your username, email, or phone number.")
                    .font(theme.typography.micro)
                    .foregroundStyle(theme.colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                ContentSection {
                    VerticalSection(alignment: .leading, spacing: 16) {
                        // MARK: - Username

                        VerticalSection(alignment: .leading, spacing: 6) { // Group username field and its error label.
                            LoginUsernameInputField(
                                text: Binding(get: { presenter.username }, set: { presenter.updateUsernameInput($0) }),
                                placeholder: "username/email/phone",
                                maximumLength: AuthInputPolicy.LoginIdentifier.maximumLength,
                                enableCredentialAutofill: AppConfig.enableCredentialAutofillForAuthFields,
                                onRejectedInput: { reason in
                                    presenter.handleRejectedUsernameInput(
                                        maximumLength: AuthInputPolicy.LoginIdentifier.maximumLength,
                                        reason: reason
                                    )
                                },
                                onAcceptedInput: {
                                    presenter.handleAcceptedUsernameInput()
                                }
                            )
                                .frame(height: 44)
                                .padding(.horizontal, theme.spacing.md)
                                .background(
                                    RoundedRectangle(cornerRadius: RadiiTokens.borderlessInput)
                                        .fill(theme.colors.inputFill)
                                )
                                .disabled(presenter.isLoading) // Disable during loading to prevent changes mid-request.

                            if let usernameError = presenter.usernameErrorText { // Only show error text when present.
                                Text(usernameError) // Render username error message.
                                    .font(theme.typography.micro) // Smaller text for helper/error copy.
                                    .foregroundStyle(theme.colors.destructive) // Semantic destructive color.
                            }
                        }

                        // MARK: - Password

                        VerticalSection(alignment: .leading, spacing: 6) { // Group password field and its error label.
                            LoginPasswordInputField(
                                text: Binding(get: { presenter.password }, set: { presenter.updatePasswordInput($0) }),
                                placeholder: "Password",
                                maximumLength: AuthInputPolicy.Password.maximumLength,
                                enableCredentialAutofill: AppConfig.enableCredentialAutofillForAuthFields,
                                onRejectedInput: { reason in
                                    presenter.handleRejectedPasswordInput(
                                        maximumLength: AuthInputPolicy.Password.maximumLength,
                                        reason: reason
                                    )
                                },
                                onAcceptedInput: {
                                    presenter.handleAcceptedPasswordInput()
                                }
                            )
                                .frame(height: 44)
                                .padding(.horizontal, theme.spacing.md)
                                .background(
                                    RoundedRectangle(cornerRadius: RadiiTokens.borderlessInput)
                                        .fill(theme.colors.inputFill)
                                )
                                .disabled(presenter.isLoading) // Disable during loading to prevent changes mid-request.

                            if let passwordError = presenter.passwordErrorText { // Only show error text when present.
                                Text(passwordError) // Render password error message.
                                    .font(theme.typography.micro) // Smaller text for helper/error copy.
                                    .foregroundStyle(theme.colors.destructive) // Semantic destructive color.
                            }
                        }

                        // MARK: - Banner Error

                        if let banner = presenter.bannerErrorText { // Only show banner when we have a non-field failure.
                            Text(banner) // Display general error message.
                                .font(theme.typography.micro) // Keep it subtle.
                                .foregroundStyle(theme.colors.destructive) // Semantic destructive color.
                                .multilineTextAlignment(.center) // Center-align in case it wraps.
                                .padding(.top, 4) // Slight spacing from fields.
                        }
                    }
                }

                // MARK: - Login Button

                HorizontalGroup(spacing: 12) {
                    PrimaryTextAction(
                        title: presenter.isLoading ? "Logging in..." : "Login",
                        isLoading: presenter.isLoading,
                        isEnabled: presenter.isLoading == false
                    ) {
                        presenter.onTapLogin() // Delegate to presenter; view never calls interactor directly.
                    }
                }

                HStack(spacing: 8) {
                    Text("Don’t have an account?")
                        .font(theme.typography.micro)
                        .foregroundStyle(theme.colors.textSecondary)

                    SecondaryTextAction(
                        title: "Sign Up",
                        role: .inline,
                        isEnabled: !presenter.isLoading
                    ) {
                        presenter.onTapSignup()
                    }
                }

                SecondaryTextAction(
                    title: "Forgot password?",
                    role: .inline,
                    isEnabled: !presenter.isLoading
                ) { // Temporary route until a real endpoint-backed flow is available.
                    presenter.onTapForgotPassword()
                }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom) // Avoid full-screen layout jumps when switching focus between fields with different keyboard internals.
        .onAppear {
            presenter.onScreenEntered()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }
}
