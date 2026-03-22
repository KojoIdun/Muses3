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
    private let telemetry: AuthenticationFeatureTelemetry
    private var cooldownDeadline: Date?
    private var cooldownTask: Task<Void, Never>?


    // MARK: - Init

    init(
        interactor: EmailVerificationInteracting,
        initialChallenge: VerificationChallengeState? = nil,
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.interactor = interactor
        self.telemetry = telemetry
        applyCooldown(until: initialChallenge?.resendAvailableAt)
    }

    deinit {
        cooldownTask?.cancel()
    }

    private func applyCooldown(until resendAvailableAt: Date?) {
        cooldownDeadline = resendAvailableAt
        cooldownTask?.cancel()

        guard let resendAvailableAt else {
            resendCooldownSecondsRemaining = 0
            return
        }

        updateCooldownRemaining(relativeTo: resendAvailableAt)

        guard resendCooldownSecondsRemaining > 0 else { return }

        cooldownTask = Task { [weak self] in
            while let self, Task.isCancelled == false {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await self.tickCooldown()
            }
        }
    }

    private func tickCooldown() {
        guard let cooldownDeadline else {
            resendCooldownSecondsRemaining = 0
            cooldownTask?.cancel()
            cooldownTask = nil
            return
        }

        updateCooldownRemaining(relativeTo: cooldownDeadline)

        if resendCooldownSecondsRemaining == 0 {
            cooldownTask?.cancel()
            cooldownTask = nil
        }
    }

    private func updateCooldownRemaining(relativeTo resendAvailableAt: Date) {
        resendCooldownSecondsRemaining = max(0, Int(ceil(resendAvailableAt.timeIntervalSinceNow)))
    }


    // MARK: - Submit Code

    func onScreenEntered() {
        telemetry.presenterScreenEntered(flow: "email_verification", screen: "email_verification", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
    }

    func submitCode(_ code: String) {
        telemetry.presenterCTATapped(flow: "email_verification", screen: "email_verification", cta: "verify", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
        telemetry.presenterStateTransitionChanged(flow: "email_verification", screen: "email_verification", from: "idle", to: "submitting", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])

        isLoading = true
        message = nil
        didVerifySuccessfully = false

        guard let verified = EmailVerificationEntity.VerifiedCode(
            EmailVerificationEntity.RawCodeInput(code)
        ) else {
            isLoading = false
            message = "Invalid verification code."
            telemetry.presenterValidationFailed(flow: "email_verification", screen: "email_verification", field: "code", reason: "invalid_code", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
            telemetry.presenterUserVisibleErrorShown(flow: "email_verification", screen: "email_verification", reason: "invalid_code", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
            return
        }

        Task {
            await interactor.confirmVerification(code: verified)
        }
    }


    // MARK: - Resend Code

    func resendCode() {
        telemetry.presenterCTATapped(flow: "email_verification", screen: "email_verification", cta: "resend_code", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])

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
            telemetry.presenterStateTransitionChanged(flow: "email_verification", screen: "email_verification", from: "submitting", to: "verified", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            isLoading = false
            self.message = message
            didVerifySuccessfully = false
            telemetry.presenterUserVisibleErrorShown(flow: "email_verification", screen: "email_verification", reason: "verification_failed", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
            telemetry.presenterStateTransitionChanged(flow: "email_verification", screen: "email_verification", from: "submitting", to: "failed", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
        }
    }

    func resendSucceeded(until resendAvailableAt: Date) async {
        await MainActor.run {
            applyCooldown(until: resendAvailableAt)
            message = "Verification code resent."
        }
    }

    func resendCooldownActive(until resendAvailableAt: Date) async {
        await MainActor.run {
            applyCooldown(until: resendAvailableAt)
        }
    }
}
