//
//  PhoneVerificationPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Presenter for the PhoneVerification feature.
//  Owns presentation state and translates interactor outputs into
//  observable UI state for SwiftUI.
//

import Foundation
import Combine

// MARK: - PhoneVerificationPresenting

protocol PhoneVerificationPresenting {
    func submitCode(_ code: String)
    func resendCode()
}

// MARK: - PhoneVerificationPresenter

@MainActor
final class PhoneVerificationPresenter: ObservableObject, PhoneVerificationPresenting {

    // MARK: - Published UI State

    /// Whether the screen is currently performing verification work.
    @Published var isLoading: Bool = false

    /// Current user-facing message.
    ///
    /// This is used for both error and lightweight status feedback
    /// to avoid widening the module surface prematurely.
    @Published var message: String?

    /// Whether phone verification completed successfully.
    @Published var didVerifySuccessfully: Bool = false

    /// Remaining resend cooldown in seconds.
    @Published var resendCooldownSecondsRemaining: Int = 0


    // MARK: - Dependencies

    /// Interactor performs business logic, backend calls, and session completion.
    private let interactor: PhoneVerificationInteracting
    private let telemetry: AuthenticationFeatureTelemetry


    // MARK: - Init

    init(interactor: PhoneVerificationInteracting, telemetry: AuthenticationFeatureTelemetry) {
        self.interactor = interactor
        self.telemetry = telemetry
    }


    // MARK: - Submit Code

    func onScreenEntered() {
        telemetry.presenterScreenEntered(flow: "phone_verification", screen: "phone_verification")
    }

    func submitCode(_ code: String) {
        telemetry.presenterCTATapped(flow: "phone_verification", screen: "phone_verification", cta: "verify")
        telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "idle", to: "submitting")

        isLoading = true
        message = nil
        didVerifySuccessfully = false

        guard let verified = PhoneVerificationEntity.VerifiedCode(
            PhoneVerificationEntity.RawCodeInput(code)
        ) else {
            isLoading = false
            message = "Invalid verification code."
            telemetry.presenterValidationFailed(flow: "phone_verification", screen: "phone_verification", field: "code", reason: "invalid_code")
            telemetry.presenterUserVisibleErrorShown(flow: "phone_verification", screen: "phone_verification", reason: "invalid_code")
            return
        }

        Task {
            await interactor.confirmVerification(code: verified)
        }
    }


    // MARK: - Resend Code

    func resendCode() {
        telemetry.presenterCTATapped(flow: "phone_verification", screen: "phone_verification", cta: "resend_code")

        message = nil

        Task {
            await interactor.resendVerification()
        }
    }
}

// MARK: - PhoneVerificationInteractorOutput

extension PhoneVerificationPresenter: PhoneVerificationInteractorOutput {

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
            telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "submitting", to: "verified")
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            isLoading = false
            self.message = message
            didVerifySuccessfully = false
            telemetry.presenterUserVisibleErrorShown(flow: "phone_verification", screen: "phone_verification", reason: "verification_failed")
            telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "submitting", to: "failed")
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
