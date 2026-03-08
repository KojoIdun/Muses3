//
//  EmailVerificationView.swift
//  Muses3
//
//  Created by Kojo  on 3/5/26.
//
//  SwiftUI view responsible for displaying the verification UI.
//
//  Responsibilities:
//  - Collect user input
//  - Display loading / error states
//  - Send events to the Presenter
//

import SwiftUI // Needed for SwiftUI UI rendering.

// MARK: - EmailVerificationView

struct EmailVerificationView: View {

    // MARK: Dependencies

    /// Presenter that drives the verification logic.
    ///
    /// The View never talks to the Interactor directly.
    private let presenter: EmailVerificationPresenting

    /// Current verification code typed by the user.
    ///
    /// Stored locally because this is purely UI state.
    @State private var code: String = ""

    /// Indicates loading state during verification.
    @State private var isLoading: Bool = false

    /// Error message displayed to the user.
    @State private var errorMessage: String?

    /// Remaining cooldown seconds for resend.
    @State private var resendCooldown: Int = 0

    // MARK: Init

    init(presenter: EmailVerificationPresenting) {
        self.presenter = presenter
    }

    // MARK: View Body

    var body: some View {

        VStack(spacing: 24) {

            // MARK: Title

            Text("Verify Your Email")
                .font(.title)
                .fontWeight(.bold)

            // MARK: Instructions

            Text("Enter the 6-digit verification code sent to your email.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            // MARK: Code Field

            TextField("123456", text: $code)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .font(.title2)
                .padding(.horizontal, 40)

            // MARK: Verify Button

            Button {

                presenter.submitCode(code)

            } label: {

                if isLoading {
                    ProgressView()
                } else {
                    Text("Verify")
                        .fontWeight(.semibold)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(isLoading || code.isEmpty)

            // MARK: Error Message

            if let error = errorMessage {

                Text(error)
                    .foregroundColor(.red)
                    .font(.footnote)
            }

            // MARK: Resend Section

            if resendCooldown > 0 {

                Text("Resend available in \(resendCooldown)s")
                    .font(.footnote)
                    .foregroundColor(.secondary)

            } else {

                Button("Resend Code") {

                    presenter.resendCode()

                }
                .font(.footnote)
            }

        }
        .padding()
    }
}

// MARK: - Presenter → View Bridge

extension EmailVerificationView: EmailVerificationViewInterface {

    func showLoading() {

        isLoading = true
    }

    func hideLoading() {

        isLoading = false
    }

    func showError(_ message: String) {

        errorMessage = message
    }

    func showVerificationSuccess() {

        isLoading = false
        errorMessage = nil
    }

    func updateResendCooldown(secondsRemaining: Int) {

        resendCooldown = secondsRemaining
    }
}
