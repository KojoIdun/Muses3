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

// MARK: - LoginView

struct LoginView: View { // SwiftUI View that renders the login screen.

    // MARK: - Presenter

    @StateObject private var presenter: LoginPresenter // StateObject keeps presenter alive across view updates.

    // MARK: - Init

    init(presenter: LoginPresenter) { // We accept a concrete presenter because Assembly constructs it.
        _presenter = StateObject(wrappedValue: presenter) // StateObject must be initialized this way when injected.
    }

    // MARK: - Body

    var body: some View { // Main view tree.

        VStack(spacing: 16) { // Vertical layout with spacing so UI breathes.

            Text("Login") // Screen title.
                .font(.largeTitle) // Make title prominent.
                .bold() // Add emphasis.

            // MARK: - Username

            VStack(alignment: .leading, spacing: 6) { // Group username field and its error label.
                LoginUsernameInputField(
                    text: Binding(get: { presenter.username }, set: { presenter.updateUsernameInput($0) }),
                    placeholder: "Username",
                    maximumLength: AuthInputPolicy.Username.maximumLength,
                    enableCredentialAutofill: AppConfig.enableCredentialAutofillForAuthFields,
                    onRejectedInput: { reason in
                        presenter.handleRejectedUsernameInput(
                            maximumLength: AuthInputPolicy.Username.maximumLength,
                            reason: reason
                        )
                    },
                    onAcceptedInput: {
                        presenter.handleAcceptedUsernameInput()
                    }
                )
                    .frame(height: 22) // Constrain UIKit representable so it behaves like a single-line text input instead of stretching vertically.
                    .padding(12) // Add padding to make field comfortable.
                    .overlay( // Draw a border so the field is visible.
                        RoundedRectangle(cornerRadius: 10) // Rounded border shape.
                            .strokeBorder(lineWidth: 1) // Stroke width for border.
                    )
                    .disabled(presenter.isLoading) // Disable during loading to prevent changes mid-request.

                if let usernameError = presenter.usernameErrorText { // Only show error text when present.
                    Text(usernameError) // Render username error message.
                        .font(.footnote) // Smaller text for helper/error copy.
                        .foregroundStyle(.red) // Red indicates error state.
                }
            }

            // MARK: - Password

            VStack(alignment: .leading, spacing: 6) { // Group password field and its error label.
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
                    .frame(height: 22) // Constrain UIKit representable so it behaves like a single-line text input instead of stretching vertically.
                    .padding(12) // Add padding for comfortable tap target.
                    .overlay( // Draw a border so the field is visible.
                        RoundedRectangle(cornerRadius: 10) // Rounded border shape.
                            .strokeBorder(lineWidth: 1) // Stroke width for border.
                    )
                    .disabled(presenter.isLoading) // Disable during loading to prevent changes mid-request.

                if let passwordError = presenter.passwordErrorText { // Only show error text when present.
                    Text(passwordError) // Render password error message.
                        .font(.footnote) // Smaller text for helper/error copy.
                        .foregroundStyle(.red) // Red indicates error state.
                }
            }

            // MARK: - Banner Error

            if let banner = presenter.bannerErrorText { // Only show banner when we have a non-field failure.
                Text(banner) // Display general error message.
                    .font(.footnote) // Keep it subtle.
                    .foregroundStyle(.red) // Red indicates error state.
                    .multilineTextAlignment(.center) // Center-align in case it wraps.
                    .padding(.top, 4) // Slight spacing from fields.
            }

            // MARK: - Login Button

            Button { // Button action triggers presenter event.
                presenter.onTapLogin() // Delegate to presenter; view never calls interactor directly.
            } label: { // Button label content.
                HStack(spacing: 10) { // Horizontal label content to include progress indicator.
                    if presenter.isLoading { // When loading, show progress indicator.
                        ProgressView() // Native spinner.
                    }
                    Text(presenter.isLoading ? "Logging in..." : "Login") // Change copy based on state.
                        .bold() // Emphasize primary action.
                }
                .frame(maxWidth: .infinity) // Full-width button.
                .padding(12) // Comfortable tap area.
            }
            .buttonStyle(.borderedProminent) // Prominent style for primary action.
            .disabled(presenter.isLoading) // Prevent double-tap while request is in flight.
            Button("Sign Up") {
                presenter.onTapSignup()

            }
        }
        .padding(24) // Screen padding.
        .ignoresSafeArea(.keyboard, edges: .bottom) // Avoid full-screen layout jumps when switching focus between fields with different keyboard internals.
    }
}
