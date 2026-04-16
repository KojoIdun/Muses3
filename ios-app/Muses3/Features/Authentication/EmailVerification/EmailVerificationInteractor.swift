import Foundation // Required for async operations and time calculations.

/// Protocol defining the responsibilities of the email verification interactor.
///
/// Using a protocol allows:
/// - unit testing with mocks
/// - dependency inversion
/// - replacement of the networking layer later
protocol EmailVerificationInteracting: AnyObject { // AnyObject keeps usage reference-based and aligns with the presenter reference graph.
    func confirmVerification(code: EmailVerificationEntity.VerifiedCode) async // Confirms the currently entered email verification code.
    func resendVerification() async // Requests a fresh email verification code while respecting cooldown rules.
}

/// Concrete implementation of the EmailVerification interactor.
///
/// This class coordinates between:
/// - Presenter
/// - APIClient
/// - SessionManager
final class EmailVerificationInteractor: EmailVerificationInteracting { // Final prevents subclassing and slightly simplifies reasoning/performance.

    // MARK: - Dependencies

    private let apiClient: any APIClient // Networking dependency used to call the backend verification endpoints.
    private let sessionManager: any SessionManaging // Session manager is the source of truth for authenticated runtime state.
    private let userID: UserID // The pending-verification user identity required by the backend.
    private let telemetry: AuthenticationFeatureTelemetry
    weak var presenter: EmailVerificationInteractorOutput? // Weak output reference prevents retain cycles in the VIPER graph.

    // MARK: - Cooldown State

    private var nextResendAvailableAt: Date? // Tracks the server-authored cooldown boundary so the UI stays aligned with backend resend policy.

    // MARK: - Initialization

    init( // Dependency injection keeps the module testable and decoupled from concrete infrastructure.
        userID: UserID, // Inject the pending-verification user identity.
        initialChallenge: VerificationChallengeState? = nil, // Optional initial backend timing from login/method-selection keeps resend behavior aligned from screen entry.
        apiClient: any APIClient, // Inject the abstract networking boundary so mocks can be used in tests.
        sessionManager: any SessionManaging, // Inject the session manager so successful verification can start an authenticated session.
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.userID = userID // Store the strongly typed user identity because verify and resend calls both depend on it.
        self.apiClient = apiClient // Store the API client because backend verification calls depend on it.
        self.sessionManager = sessionManager // Store the session manager because successful verification must start a session.
        self.telemetry = telemetry
        self.nextResendAvailableAt = initialChallenge?.resendAvailableAt
    }

    // MARK: - Verification Submission

    func confirmVerification(code: EmailVerificationEntity.VerifiedCode) async { // Presenter calls this when the user submits an already-validated email OTP.
        telemetry.verificationRequested(
            flow: "email_verification",
            operation: "confirm_verification",
            channel: VerificationInputPolicy.emailType,
            userID: userID
        )

        await presenter?.verificationDidStart() // Notify the presenter immediately so the UI can enter a loading state.

        do {
            let response = try await apiClient.confirmVerification( // Call the backend verification endpoint through the channel-aware API boundary.
                userID: userID.rawUUID, // Pass the pending-verification user identifier exactly as the backend expects it.
                code: code.value, // Pass the validated OTP value entered by the user.
                type: VerificationInputPolicy.emailType // Explicitly bind this module to the email verification channel.
            )

            guard let token = response.accessToken else { // Defensive unwrap ensures we never start a session without a real backend-issued access token.
                telemetry.verificationRequestFailed(
                    flow: "email_verification",
                    operation: "confirm_verification",
                    channel: VerificationInputPolicy.emailType,
                    reason: "missing_token",
                    userID: userID
                )
                await presenter?.verificationFailed(message: "Verification succeeded but no session token was returned.") // Fail safely instead of entering inconsistent authenticated state.
                return // Stop here because session creation cannot continue without a token.
            }

            guard let verifiedUserID = UserID(response.userId) else { // Defensive conversion ensures the backend returned a valid user identifier.
                telemetry.verificationRequestFailed(
                    flow: "email_verification",
                    operation: "confirm_verification",
                    channel: VerificationInputPolicy.emailType,
                    reason: "invalid_user_id",
                    userID: userID
                )
                await presenter?.verificationFailed(message: "Invalid user identifier.") // Fail safely instead of starting a session with malformed identity.
                return // Stop here because session creation depends on a valid typed user ID.
            }

            if let expiresAt = response.accessTokenExpiresAt {
                sessionManager.startSession( // Start the authenticated session using the server-authored lifetime whenever the backend returned one.
                    for: verifiedUserID, // Use the strongly typed user identifier to protect session state integrity.
                    token: token, // Persist the backend-issued access token so future authenticated API calls can succeed.
                    issuedAt: Date(), // Capture the local receipt time while preserving backend expiry for runtime auth checks.
                    expiresAt: expiresAt // Prefer backend expiry so the client does not guess session lifetime.
                )
            } else {
                sessionManager.startSession( // Fall back to the legacy client-side expiry path only if an older backend omitted expiry.
                    for: verifiedUserID, // Use the strongly typed user identifier to protect session state integrity.
                    token: token // Persist the backend-issued access token so future authenticated API calls can succeed.
                )
            }

            if let refreshToken = response.refreshToken,
               refreshToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                sessionManager.tokenStore.saveRefreshToken(refreshToken)
            }

            telemetry.loginSucceeded(
                userID: verifiedUserID,
                response: response
            )
            telemetry.verificationRequestSucceeded(
                flow: "email_verification",
                operation: "confirm_verification",
                channel: VerificationInputPolicy.emailType,
                userID: verifiedUserID,
                metadata: AuthenticationTelemetryResponseMetadata.login(from: response)
            )
            await presenter?.verificationSucceeded() // Notify the presenter so the UI can transition out of verification.
        } catch {
            let failureSignal = VerificationFailureSignalClassifier.classify(
                error,
                operation: .confirmCode
            )
            telemetry.verificationRequestFailed(
                flow: "email_verification",
                operation: "confirm_verification",
                channel: VerificationInputPolicy.emailType,
                reason: failureSignal.telemetryReason,
                userID: userID
            )
            await presenter?.verificationFailed(message: failureSignal.userMessage) // Surface classified verification failure so user feedback matches the actual error leaf.
        }
    }

    // MARK: - Resend Code

    func resendVerification() async { // Presenter calls this when the user taps the resend action.
        telemetry.verificationRequested(
            flow: "email_verification",
            operation: "resend_verification",
            channel: VerificationInputPolicy.emailType,
            userID: userID
        )

        if let nextResendAvailableAt { // Check server-authored cooldown state first so the UI can prevent spam taps without waiting for the backend.
            let remainingInterval = nextResendAvailableAt.timeIntervalSinceNow // Measure remaining cooldown directly against the last server response.
            if remainingInterval > 0 { // If still inside cooldown, do not hit the backend again yet.
                let remaining = Int(ceil(remainingInterval)) // Round up so the user never sees a resend enabled too early.
                telemetry.interactorRetryScheduled(flow: "email_verification", operation: "resend_verification", retryInSeconds: remaining)
                await presenter?.resendCooldownActive(until: nextResendAvailableAt) // Tell the presenter cooldown is still active using the authoritative deadline.
                return // Stop here because resend should not proceed while local cooldown is active.
            }
        }

        do {
            let response = try await apiClient.resendVerification( // Call the backend resend endpoint through the channel-aware API boundary.
                userID: userID.rawUUID, // Pass the pending-verification user identifier exactly as the backend expects it.
                type: VerificationInputPolicy.emailType // Explicitly bind this module to the email verification channel.
            )

            let backendChannel = response.channel
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased(with: Locale(identifier: "en_US_POSIX"))

            guard backendChannel == VerificationInputPolicy.emailType else {
                telemetry.verificationRequestFailed(
                    flow: "email_verification",
                    operation: "resend_verification",
                    channel: VerificationInputPolicy.emailType,
                    reason: "unexpected_backend_channel",
                    userID: userID
                )
                await presenter?.verificationFailed(message: "App/server mismatch. Please update and try again.")
                return
            }

            nextResendAvailableAt = response.resendAvailableAt // Record the server-authored next resend boundary so future taps stay aligned with backend policy.
            telemetry.verificationRequestSucceeded(
                flow: "email_verification",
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
            ) // Notify the presenter so the UI can show success feedback and the new cooldown window.
        } catch {
            let failureSignal = VerificationFailureSignalClassifier.classify(
                error,
                operation: .resendCode
            )
            telemetry.verificationRequestFailed(
                flow: "email_verification",
                operation: "resend_verification",
                channel: VerificationInputPolicy.emailType,
                reason: failureSignal.telemetryReason,
                userID: userID
            )
            await presenter?.verificationFailed(message: failureSignal.userMessage) // Surface classified resend failure so user feedback remains accurate.
        }
    }
}

// MARK: - Presenter Output Protocol

protocol EmailVerificationInteractorOutput: AnyObject { // Presenter output contract keeps the interactor independent from concrete UI types.
    func verificationDidStart() async // Called when verification begins so UI can show loading.
    func verificationSucceeded() async // Called when verification succeeds so UI can transition.
    func verificationFailed(message: String) async // Called when verification fails so UI can show a message.
    func resendSucceeded(challenge: VerificationChallengeState) async // Called when resend succeeds so UI can show confirmation and refresh cooldown/expiry state.
    func resendCooldownActive(until resendAvailableAt: Date) async // Called when resend is blocked by cooldown so UI can show remaining time.
}
