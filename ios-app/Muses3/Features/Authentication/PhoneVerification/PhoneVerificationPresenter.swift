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
final class PhoneVerificationPresenter: BasePresenter, PhoneVerificationPresenting {

    // MARK: - Published UI State

    /// Current user-facing message.
    ///
    /// This is used for both error and lightweight status feedback
    /// to avoid widening the module surface prematurely.
    @Published var message: String?

    /// Whether phone verification completed successfully.
    @Published var didVerifySuccessfully: Bool = false

    /// Remaining resend cooldown in seconds.
    @Published var resendCooldownSecondsRemaining: Int = 0

    /// Remaining verification-code lifetime in seconds when the backend provided an expiry.
    @Published var verificationExpiresInSeconds: Int? = nil

    /// True once the current backend-issued verification challenge has expired.
    @Published var isChallengeExpired: Bool = false


    // MARK: - Dependencies

    /// Interactor performs business logic, backend calls, and session completion.
    private let interactor: PhoneVerificationInteracting
    private let telemetry: AuthenticationFeatureTelemetry
    private var cooldownDeadline: Date?
    private var expirationDeadline: Date?
    private var countdownTask: Task<Void, Never>?


    // MARK: - Init

    init(
        interactor: PhoneVerificationInteracting,
        initialChallenge: VerificationChallengeState? = nil,
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.interactor = interactor
        self.telemetry = telemetry
        self.cooldownDeadline = initialChallenge?.resendAvailableAt
        self.expirationDeadline = initialChallenge?.expiresAt
        super.init()
        applyChallengeState(initialChallenge)
    }
    @MainActor
    deinit {
        countdownTask?.cancel()
    }

    private func applyChallengeState(_ challenge: VerificationChallengeState?) {
        cooldownDeadline = challenge?.resendAvailableAt
        expirationDeadline = challenge?.expiresAt
        refreshCountdownState()
        restartCountdownTaskIfNeeded()
    }

    private func restartCountdownTaskIfNeeded() {
        countdownTask?.cancel()

        let hasActiveExpiryCountdown = verificationExpiresInSeconds != nil && isChallengeExpired == false
        guard resendCooldownSecondsRemaining > 0 || hasActiveExpiryCountdown else {
            countdownTask = nil
            return
        }

        countdownTask = Task { [weak self] in
            while let self, Task.isCancelled == false {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self.tickCountdowns()
            }
        }
    }

    private func tickCountdowns() {
        refreshCountdownState()

        if resendCooldownSecondsRemaining == 0 && (verificationExpiresInSeconds == nil || isChallengeExpired) {
            countdownTask?.cancel()
            countdownTask = nil
        }
    }

    private func refreshCountdownState() {
        if let cooldownDeadline {
            resendCooldownSecondsRemaining = max(0, Int(ceil(cooldownDeadline.timeIntervalSinceNow)))
        } else {
            resendCooldownSecondsRemaining = 0
        }

        if let expirationDeadline {
            let remaining = max(0, Int(ceil(expirationDeadline.timeIntervalSinceNow)))
            verificationExpiresInSeconds = remaining
            isChallengeExpired = remaining == 0
        } else {
            verificationExpiresInSeconds = nil
            isChallengeExpired = false
        }
    }

    private func countdownTelemetryMetadata() -> [String: String] {
        var metadata: [String: String] = [
            "resend_cooldown_remaining_seconds": String(resendCooldownSecondsRemaining),
            "challenge_expired": isChallengeExpired ? "true" : "false"
        ]

        if let verificationExpiresInSeconds {
            metadata["verification_expires_in_seconds"] = String(verificationExpiresInSeconds)
        } else {
            metadata["verification_expires_in_seconds"] = "none"
        }

        return metadata
    }


    // MARK: - Submit Code

    func onScreenEntered() {
        telemetry.presenterScreenEntered(flow: "phone_verification", screen: "phone_verification", metadata: countdownTelemetryMetadata())
    }

    func submitCode(_ code: String) {
        telemetry.presenterCTATapped(flow: "phone_verification", screen: "phone_verification", cta: "verify", metadata: countdownTelemetryMetadata())
        telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "idle", to: "submitting", metadata: countdownTelemetryMetadata())

        setLoading(true)
        message = nil
        didVerifySuccessfully = false

        guard let verified = PhoneVerificationEntity.VerifiedCode(
            PhoneVerificationEntity.RawCodeInput(code)
        ) else {
            setLoading(false)
            message = "Invalid verification code."
            telemetry.presenterValidationFailed(flow: "phone_verification", screen: "phone_verification", field: "code", reason: "invalid_code", metadata: countdownTelemetryMetadata())
            telemetry.presenterUserVisibleErrorShown(flow: "phone_verification", screen: "phone_verification", reason: "invalid_code", metadata: countdownTelemetryMetadata())
            return
        }

        Task {
            await interactor.confirmVerification(code: verified)
        }
    }


    // MARK: - Resend Code

    func resendCode() {
        telemetry.presenterCTATapped(flow: "phone_verification", screen: "phone_verification", cta: "resend_code", metadata: countdownTelemetryMetadata())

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
            setLoading(true)
            message = nil
        }
    }

    func verificationSucceeded() async {
        await MainActor.run {
            setLoading(false)
            message = nil
            didVerifySuccessfully = true
            countdownTask?.cancel()
            countdownTask = nil
            telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "submitting", to: "verified", metadata: countdownTelemetryMetadata())
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            setLoading(false)
            self.message = message
            didVerifySuccessfully = false
            telemetry.presenterUserVisibleErrorShown(flow: "phone_verification", screen: "phone_verification", reason: "verification_failed", metadata: countdownTelemetryMetadata())
            telemetry.presenterStateTransitionChanged(flow: "phone_verification", screen: "phone_verification", from: "submitting", to: "failed", metadata: countdownTelemetryMetadata())
        }
    }

    func resendSucceeded(challenge: VerificationChallengeState) async {
        await MainActor.run {
            applyChallengeState(challenge)
            message = "Verification code resent."
        }
    }

    func resendCooldownActive(until resendAvailableAt: Date) async {
        await MainActor.run {
            applyChallengeState(
                VerificationChallengeState(
                    channel: "phone",
                    expiresAt: expirationDeadline,
                    resendAvailableAt: resendAvailableAt
                )
            )
        }
    }
}
