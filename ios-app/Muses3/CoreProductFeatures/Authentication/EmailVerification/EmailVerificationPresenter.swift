//
//  EmailVerificationPresenter.swift
//  Muses3
//
//  Created by Kojo Idun
//
//  Controls presentation state for the email verification screen.
//
//  SwiftUI note:
//  This presenter is an ObservableObject instead of holding a `view` reference.
//  The SwiftUI view observes this presenter and renders from published state.
//

import Foundation
import Combine

/// Protocol describing what the View can call on the Presenter.
protocol EmailVerificationPresenting {

    /// Called when the user submits a verification code.
    func submitCode(_ code: String)

    /// Called when the user taps resend.
    func resendCode()
}

/// Presenter implementation.
///
/// This object:
/// - accepts user intent from the SwiftUI view
/// - validates lightweight presentation-side input
/// - delegates business/network work to the interactor
/// - publishes UI state for the view to render
@MainActor
final class EmailVerificationPresenter: ObservableObject, EmailVerificationPresenting {

    // MARK: - Published UI State

    /// Whether the screen should show a loading state.
    @Published var isLoading: Bool = false

    /// Current user-facing error or status message.
    @Published var message: String?

    /// Whether verification has completed successfully.
    ///
    /// This allows the view to react to success explicitly instead of relying
    /// on an imperative callback into a SwiftUI struct.
    @Published var didVerifySuccessfully: Bool = false

    /// Remaining resend cooldown in seconds.
    @Published var resendCooldownSecondsRemaining: Int = 0


    // MARK: - Dependencies

    /// Business-logic dependency.
    ///
    /// The presenter must not perform verification or resend work directly.
    private let interactor: EmailVerificationInteracting


    // MARK: - Init

    init(interactor: EmailVerificationInteracting) {
        self.interactor = interactor
    }


    // MARK: - Submit Code

    func submitCode(_ code: String) {

        isLoading = true
        message = nil
        didVerifySuccessfully = false

        guard let verified = EmailVerificationEntity.VerifiedCode(
            EmailVerificationEntity.RawCodeInput(code)
        ) else {
            isLoading = false
            message = "Invalid verification code."
            return
        }

        Task {
            await interactor.confirmVerification(code: verified)
        }
    }


    // MARK: - Resend Code

    func resendCode() {

        message = nil

        Task {
            await interactor.resendVerification()
        }
    }
}

// MARK: - Interactor Output

extension EmailVerificationPresenter: EmailVerificationInteractorOutput {

    func verificationDidStart() async {
        await MainActor.run {
            isLoading = true
            message = nil
        }
    }

    func verificationSucceeded() async {
        await MainActor.run {
            isLoading = false
            message = nil
            didVerifySuccessfully = true
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            isLoading = false
            self.message = message
            didVerifySuccessfully = false
        }
    }

    func resendSucceeded() async {
        await MainActor.run {
            message = "Verification code resent."
        }
    }

    func resendCooldownActive(secondsRemaining: Int) async {
        await MainActor.run {
            resendCooldownSecondsRemaining = secondsRemaining
        }
    }
}
