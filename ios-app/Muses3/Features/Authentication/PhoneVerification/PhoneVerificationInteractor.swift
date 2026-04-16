//
//  PhoneVerificationInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Interactor for phone verification.
//  Owns backend calls, local resend cooldown behavior,
//  session start after successful verification,
//  and lightweight analytics hooks for verification flow milestones.
//

import Foundation // Required for async work, Date, and TimeInterval used by resend cooldown logic.

// MARK: - PhoneVerificationInteracting

protocol PhoneVerificationInteracting: AnyObject { // AnyObject keeps the dependency reference-based and aligned with the rest of the feature graph.
    func confirmVerification(code: PhoneVerificationEntity.VerifiedCode) async // Confirms the validated phone verification code against the backend.
    func resendVerification() async // Requests a fresh phone verification code while respecting cooldown rules.
}

// MARK: - PhoneVerificationAnalyticsTracking

protocol PhoneVerificationAnalyticsTracking { // Lightweight analytics boundary keeps this feature ready for future analytics wiring without coupling to a concrete analytics system.
    func trackPhoneVerificationStarted() // Called when a phone verification network attempt begins so the auth funnel can be measured later.
    func trackPhoneVerificationSucceeded() // Called when phone verification completes successfully so conversion can be tracked later.
    func trackPhoneVerificationFailed() // Called when phone verification fails so auth friction can be analyzed later.
    func trackPhoneResendAttempted() // Called when resend is attempted so resend usage can be measured later.
    func trackPhoneResendSucceeded() // Called when resend succeeds so delivery path success can be measured later.
    func trackPhoneResendCooldownBlocked() // Called when resend is blocked by cooldown so auth friction/drop-off can be measured later.
}

// MARK: - NoOpPhoneVerificationAnalyticsTracker

struct NoOpPhoneVerificationAnalyticsTracker: PhoneVerificationAnalyticsTracking { // Default no-op implementation keeps the module compile-safe until the real analytics system is built.
    func trackPhoneVerificationStarted() {} // Intentionally no-op until real analytics infrastructure is wired.
    func trackPhoneVerificationSucceeded() {} // Intentionally no-op until real analytics infrastructure is wired.
    func trackPhoneVerificationFailed() {} // Intentionally no-op until real analytics infrastructure is wired.
    func trackPhoneResendAttempted() {} // Intentionally no-op until real analytics infrastructure is wired.
    func trackPhoneResendSucceeded() {} // Intentionally no-op until real analytics infrastructure is wired.
    func trackPhoneResendCooldownBlocked() {} // Intentionally no-op until real analytics infrastructure is wired.
}

// MARK: - PhoneVerificationInteractor

final class PhoneVerificationInteractor: PhoneVerificationInteracting { // Final prevents subclassing and keeps the module behavior predictable.

    // MARK: - Dependencies

    private let apiClient: any APIClient // Abstract networking boundary used for verification and resend calls.
    private let sessionManager: any SessionManaging // Session manager is needed so a successful verification can establish authenticated app state.
    private let userID: UserID // Pending-verification user identity required by the backend.
    private let analytics: any PhoneVerificationAnalyticsTracking // Lightweight analytics boundary keeps this interactor ready for later analytics system wiring.
    private let telemetry: AuthenticationFeatureTelemetry

    weak var presenter: PhoneVerificationInteractorOutput? // Weak output reference avoids retain cycles between interactor and presenter.

    // MARK: - Cooldown State

    private var nextResendAvailableAt: Date? // Tracks the server-authored cooldown boundary so repeated taps stay aligned with backend policy.

    // MARK: - Init

    init( // Dependency-injection initializer keeps the module testable and avoids hidden globals.
        userID: UserID, // Inject the verified user's identity because verify and resend both depend on it.
        initialChallenge: VerificationChallengeState? = nil, // Optional initial backend timing from login/method-selection keeps resend behavior aligned from screen entry.
        apiClient: any APIClient, // Inject the abstract API boundary so tests can swap in mocks.
        sessionManager: any SessionManaging, // Inject the session manager so successful verification can start a session.
        analytics: any PhoneVerificationAnalyticsTracking = NoOpPhoneVerificationAnalyticsTracker(), // Default no-op tracker keeps current assembly code simple while preserving the analytics seam.
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.userID = userID // Store the user identity because all backend verification calls need it.
        self.apiClient = apiClient // Store the API client because this interactor delegates network work through it.
        self.sessionManager = sessionManager // Store the session manager because verified auth completion must update global session state.
        self.analytics = analytics // Store the analytics boundary because this interactor is the right place to record coarse verification milestones later.
        self.telemetry = telemetry
        self.nextResendAvailableAt = initialChallenge?.resendAvailableAt
    }

    // MARK: - Confirm Verification

    func confirmVerification(code: PhoneVerificationEntity.VerifiedCode) async { // Called by the presenter after local validation succeeds.

        analytics.trackPhoneVerificationStarted() // Record that a verification attempt actually began without storing the sensitive OTP itself.
        telemetry.verificationRequested(
            flow: "phone_verification",
            operation: "confirm_verification",
            channel: VerificationInputPolicy.phoneType,
            userID: userID
        )

        await presenter?.verificationDidStart() // Notify the presenter immediately so the UI can show loading.

        do {
            let response = try await apiClient.confirmVerification( // Submit the verification code to the backend using the shared channel-aware API.
                userID: userID.rawUUID, // Pass the strongly typed user ID as the UUID the backend expects.
                code: code.value, // Pass the already-validated 6-digit code to avoid duplicate low-level validation here.
                type: VerificationInputPolicy.phoneType // Explicitly bind this module to the phone verification channel.
            )

            guard let token = response.accessToken?.trimmingCharacters(in: .whitespacesAndNewlines), token.isEmpty == false else { // Verification success must return a usable access token because successful verification completes login.
                analytics.trackPhoneVerificationFailed() // Record failure because auth completion could not proceed.
                telemetry.verificationRequestFailed(
                    flow: "phone_verification",
                    operation: "confirm_verification",
                    channel: VerificationInputPolicy.phoneType,
                    reason: "missing_token",
                    userID: userID
                )
                await presenter?.verificationFailed(message: "Verification succeeded but no session token was returned.") // Fail safely instead of entering inconsistent auth state.
                return // Stop here because session startup cannot continue without a valid token.
            }

            guard let verifiedUserID = UserID(response.userId) else { // Convert the backend UUID into the app’s strong UserID type.
                analytics.trackPhoneVerificationFailed() // Record failure because the returned identity was not usable.
                telemetry.verificationRequestFailed(
                    flow: "phone_verification",
                    operation: "confirm_verification",
                    channel: VerificationInputPolicy.phoneType,
                    reason: "invalid_user_id",
                    userID: userID
                )
                await presenter?.verificationFailed(message: "Invalid user identifier.") // Fail safely if the server returned malformed identity data.
                return // Stop here because session creation depends on valid typed identity.
            }

            if let expiresAt = response.accessTokenExpiresAt {
                sessionManager.startSession( // Start the authenticated app session using the backend-authored lifetime whenever it is available.
                    for: verifiedUserID, // Use the strongly typed user identifier to keep session state consistent.
                    token: token, // Store the backend-issued access token because future authenticated calls depend on it.
                    issuedAt: Date(), // Capture local receipt time while preserving server expiry for runtime auth checks.
                    expiresAt: expiresAt // Prefer backend expiry so the client does not guess session lifetime.
                )
            } else {
                sessionManager.startSession( // Fall back to the legacy client-side expiry path only if an older backend omitted expiry.
                    for: verifiedUserID, // Use the strongly typed user identifier to keep session state consistent.
                    token: token // Store the backend-issued access token because future authenticated calls depend on it.
                )
            }

            if let refreshToken = response.refreshToken,
               refreshToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                sessionManager.tokenStore.saveRefreshToken(refreshToken)
            }

            analytics.trackPhoneVerificationSucceeded() // Record success only after session state has been established correctly.
            telemetry.loginSucceeded(
                userID: verifiedUserID,
                response: response
            )
            telemetry.verificationRequestSucceeded(
                flow: "phone_verification",
                operation: "confirm_verification",
                channel: VerificationInputPolicy.phoneType,
                userID: verifiedUserID,
                metadata: AuthenticationTelemetryResponseMetadata.login(from: response)
            )
            await presenter?.verificationSucceeded() // Tell the presenter verification completed so the UI can transition out of this screen.
        } catch {
            let failureSignal = VerificationFailureSignalClassifier.classify(
                error,
                operation: .confirmCode
            )
            analytics.trackPhoneVerificationFailed() // Record verification failure without leaking sensitive request data.
            telemetry.verificationRequestFailed(
                flow: "phone_verification",
                operation: "confirm_verification",
                channel: VerificationInputPolicy.phoneType,
                reason: failureSignal.telemetryReason,
                userID: userID
            )
            await presenter?.verificationFailed(message: failureSignal.userMessage) // Surface classified failure so UI messaging matches the concrete verification issue.
        }
    }

    // MARK: - Resend Verification

    func resendVerification() async { // Called by the presenter when the user taps the resend action.

        analytics.trackPhoneResendAttempted() // Record resend intent because OTP resend frequency is useful auth-funnel telemetry.
        telemetry.verificationRequested(
            flow: "phone_verification",
            operation: "resend_verification",
            channel: VerificationInputPolicy.phoneType,
            userID: userID
        )

        if let nextResendAvailableAt { // Check whether the backend still considers resend to be in cooldown.
            let remainingInterval = nextResendAvailableAt.timeIntervalSinceNow // Compute remaining cooldown directly from the last server response.
            if remainingInterval > 0 { // Prevent rapid repeated requests while still inside the cooldown window.
                let remaining = Int(ceil(remainingInterval)) // Round up so the client never enables resend before the server does.
                analytics.trackPhoneResendCooldownBlocked() // Record that resend was blocked locally because repeated resend friction is useful to understand later.
                telemetry.interactorRetryScheduled(flow: "phone_verification", operation: "resend_verification", retryInSeconds: remaining)
                await presenter?.resendCooldownActive(until: nextResendAvailableAt) // Inform the presenter that resend is currently blocked by cooldown.
                return // Stop here because another resend should not be attempted yet.
            }
        }

        do {
            let response = try await apiClient.resendVerification( // Request a fresh code using the same shared channel-aware API boundary.
                userID: userID.rawUUID, // Pass the backend-facing UUID for the user whose verification is pending.
                type: VerificationInputPolicy.phoneType // Explicitly bind this resend request to the phone verification channel.
            )

            let backendChannel = response.channel
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased(with: Locale(identifier: "en_US_POSIX"))

            guard backendChannel == VerificationInputPolicy.phoneType else {
                analytics.trackPhoneVerificationFailed() // Treat an unexpected channel as a failed verification-related backend response because the module cannot proceed safely.
                telemetry.verificationRequestFailed(
                    flow: "phone_verification",
                    operation: "resend_verification",
                    channel: VerificationInputPolicy.phoneType,
                    reason: "unexpected_backend_channel",
                    userID: userID
                )
                await presenter?.verificationFailed(message: "App/server mismatch. Please update and try again.")
                return
            }

            nextResendAvailableAt = response.resendAvailableAt // Record the authoritative next resend boundary returned by the backend.
            analytics.trackPhoneResendSucceeded() // Record resend success without including destination or OTP contents.
            telemetry.verificationRequestSucceeded(
                flow: "phone_verification",
                operation: "resend_verification",
                channel: backendChannel,
                userID: userID,
                metadata: AuthenticationTelemetryResponseMetadata.verificationResend(from: response)
            )
            await presenter?.resendSucceeded(
                challenge: VerificationChallengeState(
                    channel: backendChannel,
                    expiresAt: response.expiresAt,
                    resendAvailableAt: response.resendAvailableAt
                )
            ) // Notify the presenter using the full backend-authored challenge state so phone resend UI stays aligned with both cooldown and expiry.
        } catch {
            let failureSignal = VerificationFailureSignalClassifier.classify(
                error,
                operation: .resendCode
            )
            telemetry.verificationRequestFailed(
                flow: "phone_verification",
                operation: "resend_verification",
                channel: VerificationInputPolicy.phoneType,
                reason: failureSignal.telemetryReason,
                userID: userID
            )
            await presenter?.verificationFailed(message: failureSignal.userMessage) // Surface classified resend failures through the existing error path for consistent UX.
        }
    }
}

// MARK: - PhoneVerificationInteractorOutput

protocol PhoneVerificationInteractorOutput: AnyObject { // Presenter output contract keeps the interactor decoupled from concrete UI types.
    func verificationDidStart() async // Called when verification begins so the presenter can show loading.
    func verificationSucceeded() async // Called when verification succeeds so the presenter can update the UI.
    func verificationFailed(message: String) async // Called when verification or resend fails so the presenter can show an error.
    func resendSucceeded(challenge: VerificationChallengeState) async // Called when resend succeeds so the presenter can refresh both cooldown and expiry from backend-authored timing.
    func resendCooldownActive(until resendAvailableAt: Date) async // Called when resend is locally throttled so the presenter can show remaining time.
}
