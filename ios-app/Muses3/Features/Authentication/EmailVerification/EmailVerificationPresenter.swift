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

    /// Remaining verification-code lifetime in seconds when the backend provided an expiry.
    @Published var verificationExpiresInSeconds: Int? = nil

    /// True once the current backend-issued verification challenge has expired.
    @Published var isChallengeExpired: Bool = false


    // MARK: - Dependencies

    /// Business-logic dependency.
    ///
    /// The presenter must not perform verification or resend work directly.
    private let interactor: EmailVerificationInteracting
    private let telemetry: AuthenticationFeatureTelemetry
    private var cooldownDeadline: Date?
    private var expirationDeadline: Date?
    private var countdownTask: Task<Void, Never>?


    // MARK: - Init

    init(
        interactor: EmailVerificationInteracting,
        initialChallenge: VerificationChallengeState? = nil,
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.interactor = interactor
        self.telemetry = telemetry
        applyChallengeState(initialChallenge)
    }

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
                await self.tickCountdowns()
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
    /// Builds telemetry metadata representing the current countdown + challenge state.
    ///
    /// Why this exists:
    /// - Every telemetry event in this presenter includes countdown context
    /// - Prevents duplication across 10+ telemetry calls
    /// - Ensures consistent schema for analytics ingestion
    ///
    /// What depends on this:
    /// - ALL telemetry calls in this presenter
    /// - Future analytics pipeline for resend/expiry behavior analysis
    private func countdownTelemetryMetadata() -> [String: Any] {

        return [
            // Remaining seconds before user can request another verification code
            "resend_cooldown_remaining": resendCooldownSecondsRemaining,

            // Remaining lifetime of the verification code (if provided by backend)
            "verification_expires_in": verificationExpiresInSeconds as Any,

            // Whether the current verification challenge is expired
            "is_challenge_expired": isChallengeExpired,

            // Whether resend action is currently allowed
            "can_resend": resendCooldownSecondsRemaining == 0,

            // Timestamp for event ordering + analytics correlation
            "timestamp": Date().timeIntervalSince1970
        ]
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
        telemetry.presenterScreenEntered(flow: "email_verification", screen: "email_verification", metadata: countdownTelemetryMetadata())
    }

    func submitCode(_ code: String) {
        telemetry.presenterCTATapped(flow: "email_verification", screen: "email_verification", cta: "verify", metadata: countdownTelemetryMetadata())
        telemetry.presenterStateTransitionChanged(flow: "email_verification", screen: "email_verification", from: "idle", to: "submitting", metadata: countdownTelemetryMetadata())

        isLoading = true
        message = nil
        didVerifySuccessfully = false

        guard let verified = EmailVerificationEntity.VerifiedCode(
            EmailVerificationEntity.RawCodeInput(code)
        ) else {
            isLoading = false
            message = "Invalid verification code."
            telemetry.presenterValidationFailed(flow: "email_verification", screen: "email_verification", field: "code", reason: "invalid_code", metadata: countdownTelemetryMetadata())
            telemetry.presenterUserVisibleErrorShown(flow: "email_verification", screen: "email_verification", reason: "invalid_code", metadata: countdownTelemetryMetadata())
            return
        }

        Task {
            await interactor.confirmVerification(code: verified)
        }
    }


    // MARK: - Resend Code

    func resendCode() {
        telemetry.presenterCTATapped(flow: "email_verification", screen: "email_verification", cta: "resend_code", metadata: countdownTelemetryMetadata())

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
            countdownTask?.cancel()
            countdownTask = nil
            telemetry.presenterStateTransitionChanged(flow: "email_verification", screen: "email_verification", from: "submitting", to: "verified", metadata: countdownTelemetryMetadata())
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            isLoading = false
            self.message = message
            didVerifySuccessfully = false
            telemetry.presenterUserVisibleErrorShown(flow: "email_verification", screen: "email_verification", reason: "verification_failed", metadata: countdownTelemetryMetadata())
            telemetry.presenterStateTransitionChanged(flow: "email_verification", screen: "email_verification", from: "submitting", to: "failed", metadata: countdownTelemetryMetadata())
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
                    channel: "email",
                    expiresAt: expirationDeadline,
                    resendAvailableAt: resendAvailableAt
                )
            )
        }
    }
}
