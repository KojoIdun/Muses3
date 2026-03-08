//
//  PhoneVerificationPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Presenter for the PhoneVerification feature.
//  Owns view state transitions and translates interactor outputs into UI updates.
//

import Foundation // Needed for protocol definitions and general Swift types.

// MARK: - PhoneVerificationPresenting

protocol PhoneVerificationPresenting { // View depends on this protocol so it stays decoupled from the concrete presenter type.
    func submitCode(_ code: String) // Called when the user taps Verify.
    func resendCode() // Called when the user taps Resend Code.
}

// MARK: - PhoneVerificationViewInterface

protocol PhoneVerificationViewInterface: AnyObject { // Class-bound so the presenter can hold a weak reference and avoid retain cycles.
    func showLoading() // Instructs the view to display a loading state.
    func hideLoading() // Instructs the view to remove the loading state.
    func showError(_ message: String) // Instructs the view to display an error message.
    func showVerificationSuccess() // Instructs the view to reflect successful verification.
    func updateResendCooldown(secondsRemaining: Int) // Instructs the view to show resend cooldown feedback.
}

// MARK: - PhoneVerificationPresenter

final class PhoneVerificationPresenter: PhoneVerificationPresenting { // Final keeps presenter behavior fixed and easy to reason about.

    // MARK: - Dependencies

    private let interactor: PhoneVerificationInteracting // Interactor performs validation-dependent backend work and session completion.

    weak var view: PhoneVerificationViewInterface? // Weak view reference avoids a retain cycle between presenter and view.

    // MARK: - Init

    init(interactor: PhoneVerificationInteracting) { // Dependency injection keeps the presenter testable and modular.
        self.interactor = interactor // Store the interactor because all user actions delegate into business logic through it.
    }

    // MARK: - Submit Code

    func submitCode(_ code: String) { // Called by the view when the user submits a phone verification code.

        view?.showLoading() // Immediately show loading so the UI responds as soon as the user taps Verify.

        guard let verified = PhoneVerificationEntity.VerifiedCode( // Validate the raw UI string before any interactor/network work starts.
            PhoneVerificationEntity.RawCodeInput(code) // Wrap the raw string in the entity boundary type so validation stays centralized.
        ) else {
            view?.hideLoading() // Remove loading because verification cannot proceed with invalid input.
            view?.showError("Invalid verification code.") // Tell the user the local input is malformed.
            return // Stop here because invalid input must not reach the interactor.
        }

        Task { // Launch async work so the main thread remains responsive.
            await interactor.confirmVerification(code: verified) // Delegate the verified code to the interactor for backend confirmation.
        }
    }

    // MARK: - Resend Code

    func resendCode() { // Called by the view when the user taps the resend action.
        Task { // Launch async work so the UI remains responsive.
            await interactor.resendVerification() // Delegate resend behavior to the interactor so cooldown and networking stay out of the view.
        }
    }
}

// MARK: - PhoneVerificationInteractorOutput

extension PhoneVerificationPresenter: PhoneVerificationInteractorOutput { // Presenter implements the interactor output contract so it can translate results into view updates.

    func verificationDidStart() async { // Called by the interactor when verification work begins.
        await MainActor.run { // Ensure UI calls happen on the main actor because the view is UI state.
            view?.showLoading() // Tell the view to display loading while backend verification is in flight.
        }
    }

    func verificationSucceeded() async { // Called by the interactor when verification completed successfully.
        await MainActor.run { // Ensure UI calls happen on the main actor because the view is UI state.
            view?.hideLoading() // Stop the loading state because work has completed.
            view?.showVerificationSuccess() // Tell the view to reflect success before app-level routing/session flips take over.
        }
    }

    func verificationFailed(message: String) async { // Called by the interactor when verification or resend fails.
        await MainActor.run { // Ensure UI calls happen on the main actor because the view is UI state.
            view?.hideLoading() // Remove loading because the operation finished with an error.
            view?.showError(message) // Surface the failure message to the user.
        }
    }

    func resendSucceeded() async { // Called by the interactor when resend succeeded.
        await MainActor.run { // Ensure UI calls happen on the main actor because the view is UI state.
            view?.showError("Verification code resent.") // Reuse the existing lightweight feedback style used by your email module.
        }
    }

    func resendCooldownActive(secondsRemaining: Int) async { // Called by the interactor when a resend is blocked by local cooldown.
        await MainActor.run { // Ensure UI calls happen on the main actor because the view is UI state.
            view?.updateResendCooldown(secondsRemaining: secondsRemaining) // Tell the view to display the cooldown countdown.
        }
    }
}
