//  EmailVerificationPresenter.swift
//  Muses3
//  Created by Kojo Idun
//  Controls UI state for the verification screen.
//

import Foundation

/// Protocol describing what the View can call on the Presenter.
protocol EmailVerificationPresenting {

    /// Called when user submits verification code.
    func submitCode(_ code: String)

    /// Called when user taps resend.
    func resendCode()
}

/// Protocol describing what the Presenter sends to the View.
protocol EmailVerificationViewInterface: AnyObject {

    func showLoading()
    func hideLoading()

    func showError(_ message: String)

    func showVerificationSuccess()

    func updateResendCooldown(secondsRemaining: Int)
}

/// Presenter implementation.
final class EmailVerificationPresenter: EmailVerificationPresenting {

    // MARK: Dependencies

    private let interactor: EmailVerificationInteracting

    weak var view: EmailVerificationViewInterface?

    // MARK: Init

    init(interactor: EmailVerificationInteracting) {
        self.interactor = interactor
    }

    // MARK: Submit Code

    func submitCode(_ code: String) {

        view?.showLoading()

        guard let verified = EmailVerificationEntity.VerifiedCode(
            EmailVerificationEntity.RawCodeInput(code)
        ) else {

            view?.hideLoading()
            view?.showError("Invalid verification code.")
            return
        }

        Task {
            await interactor.confirmVerification(code: verified)
        }
    }

    // MARK: Resend Code

    func resendCode() {

        Task {
            await interactor.resendVerification()
        }
    }
}

// MARK: Interactor Output

extension EmailVerificationPresenter: EmailVerificationInteractorOutput {

    func verificationDidStart() async {

        await MainActor.run {
            view?.showLoading()
        }
    }

    func verificationSucceeded() async {

        await MainActor.run {
            view?.hideLoading()
            view?.showVerificationSuccess()
        }
    }

    func verificationFailed(message: String) async {

        await MainActor.run {
            view?.hideLoading()
            view?.showError(message)
        }
    }

    func resendSucceeded() async {

        await MainActor.run {
            view?.showError("Verification code resent.")
        }
    }

    func resendCooldownActive(secondsRemaining: Int) async {

        await MainActor.run {
            view?.updateResendCooldown(secondsRemaining: secondsRemaining)
        }
    }
}
