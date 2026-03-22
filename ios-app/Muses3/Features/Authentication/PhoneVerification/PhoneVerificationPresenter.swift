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
    private var cooldownDeadline: Date?
    private var cooldownTask: Task<Void, Never>?


    // MARK: - Init

    init(
        interactor: PhoneVerificationInteracting,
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
        telemetry.presenterScreenEntered(flow: "phone_verification", screen: "phone_verification", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
    }

    func submitCode(_ code: String) {
        telemetry.presenterCTATapped(flow: "phone_verification", screen: "phone_verification", cta: "verify", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
        telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "idle", to: "submitting", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])

        isLoading = true
        message = nil
        didVerifySuccessfully = false

        guard let verified = PhoneVerificationEntity.VerifiedCode(
            PhoneVerificationEntity.RawCodeInput(code)
        ) else {
            isLoading = false
            message = "Invalid verification code."
            telemetry.presenterValidationFailed(flow: "phone_verification", screen: "phone_verification", field: "code", reason: "invalid_code", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
            telemetry.presenterUserVisibleErrorShown(flow: "phone_verification", screen: "phone_verification", reason: "invalid_code", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
            return
        }

        Task {
            await interactor.confirmVerification(code: verified)
        }
    }


    // MARK: - Resend Code

    func resendCode() {
        telemetry.presenterCTATapped(flow: "phone_verification", screen: "phone_verification", cta: "resend_code", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])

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
            telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "submitting", to: "verified", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            isLoading = false
            self.message = message
            didVerifySuccessfully = false
            telemetry.presenterUserVisibleErrorShown(flow: "phone_verification", screen: "phone_verification", reason: "verification_failed", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
            telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "submitting", to: "failed", metadata: ["cooldown_remaining": String(resendCooldownSecondsRemaining)])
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
