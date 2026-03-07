//
//  EmailVerificationInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/5/26.
//
//
//  PURPOSE
//  -------
//  This file implements the Interactor for the EmailVerification VIPER module.
//
//  In VIPER architecture:
//
//      View        → collects user input
//      Presenter   → prepares data for display
//      Interactor  → executes business logic
//      Entity      → structured data models
//
//  The Interactor is responsible for:
//
//      • validating verification codes
//      • calling the networking layer
//      • managing session creation
//      • enforcing resend cooldown rules
//      • reporting results back to the Presenter
//
//  IMPORTANT:
//
//  The Interactor NEVER:
//
//      ❌ manipulates UI
//      ❌ owns routing
//      ❌ directly references SwiftUI
//
//  Instead:
//
//      Presenter → calls Interactor
//      Interactor → calls Infrastructure
//      Interactor → returns result to Presenter
//

import Foundation // Required for async operations and time calculations.

/// Protocol defining the responsibilities of the verification interactor.
///
/// Using a protocol allows:
///
///     • unit testing with mocks
///     • dependency inversion
///     • replacement of networking layer later
///
/// The Presenter depends on this protocol rather than the concrete class.
protocol EmailVerificationInteracting {

    /// Submits a verification code for confirmation.
    ///
    /// - Parameter code: Validated OTP code.
    ///
    /// This function triggers the backend verification endpoint.
    func confirmVerification(code: EmailVerificationEntity.VerifiedCode) async

    /// Requests a resend of the verification code.
    ///
    /// This calls the `/auth/resend` endpoint on the server.
    func resendVerification() async
}

/// Concrete implementation of the verification interactor.
///
/// This class coordinates between:
///
///     Presenter
///     APIClient
///     SessionManager
///
final class EmailVerificationInteractor: EmailVerificationInteracting {

    // MARK: ------------------------------------------------------------
    // MARK: Dependencies
    // MARK: ------------------------------------------------------------

    /// Networking layer used to communicate with the backend.
    ///
    /// This dependency allows the interactor to call:
    ///
    ///     POST /auth/verify
    ///     POST /auth/resend
    ///
    /// The concrete implementation will be `VaporAPIClient`.
    private let apiClient: APIClient

    /// Session manager responsible for storing authenticated sessions.
    ///
    /// Once verification succeeds,
    /// this dependency will create the runtime session.
    private let sessionManager: SessionManaging

    /// Reference to the presenter.
    ///
    /// This allows the interactor to notify UI logic of state changes.
    ///
    /// The reference is weak to avoid retain cycles:
    ///
    ///     View → Presenter → Interactor
    ///                    ↘︎ Presenter
    weak var presenter: EmailVerificationInteractorOutput?
    
    
    
    private let userID: UserID

    // MARK: ------------------------------------------------------------
    // MARK: Cooldown State
    // MARK: ------------------------------------------------------------

    /// Timestamp when the last resend occurred.
    ///
    /// Used to enforce resend cooldown rules.
    private var lastResendTime: Date?

    /// Cooldown duration in seconds.
    ///
    /// Prevents abuse of the resend endpoint.
    ///
    /// This value should match backend policy.
    private let resendCooldown: TimeInterval = 30

    // MARK: ------------------------------------------------------------
    // MARK: Initialization
    // MARK: ------------------------------------------------------------

    /// Initializes the interactor with required dependencies.
    ///
    /// Dependency injection is used here to keep the module testable.
    init(
        userID: UserID,
        apiClient: APIClient,
        sessionManager: SessionManaging
    ) {
        self.userID = userID
        self.apiClient = apiClient
        self.sessionManager = sessionManager
    }
    // MARK: ------------------------------------------------------------
    // MARK: Verification Submission
    // MARK: ------------------------------------------------------------

    /// Attempts to verify the OTP code.
    ///
    /// This method performs the following sequence:
    ///
    ///     Presenter → Interactor
    ///     Interactor → APIClient
    ///     APIClient → Backend
    ///     Backend → Response DTO
    ///     Interactor → SessionManager
    ///     Interactor → Presenter
    ///
    func confirmVerification(code: EmailVerificationEntity.VerifiedCode) async {

        /// Notify presenter that verification has started.
        ///
        /// This typically triggers a loading state in the UI.
        await presenter?.verificationDidStart()

        do {

            /// Call backend verification endpoint.
            ///
            /// This performs:
            ///
            ///     POST /auth/verify
            ///
            /// The backend will:
            ///
            ///     validate OTP
            ///     check expiration
            ///     check attempt count
            ///     create session
            ///
            let response = try await apiClient.confirmVerification(
                userID: userID.rawUUID,
                code: code.value
            )

            /// Extract session token from response.
            ///
            /// If the server returned nil,
            /// something went wrong in the backend pipeline.
            /// Safely unwrap the session token returned by the server.
            ///
            /// The backend should always return a token after successful verification,
            /// but defensive programming ensures we never start a session with invalid data.
            guard let token = response.token else {
                
                /// If the token is missing something went wrong server-side.
                /// This prevents the app from entering an inconsistent authenticated state.
                await presenter?.verificationFailed(
                    message: "Verification succeeded but no session token was returned."
                )
                
                return
            }

            /// Safely convert the returned user identifier into the strongly-typed UserID entity.
            ///
            /// The UserID initializer may fail if the backend returned malformed data.
            guard let verifiedUserID = UserID(response.userId) else {
                
                /// Prevent starting a session with an invalid identifier.
                await presenter?.verificationFailed(
                    message: "Invalid user identifier."
                )
                
                return
            }

            /// Start the authenticated session.
            ///
            /// The SessionManager will publish state changes that the AppCoordinator
            /// listens for, which will transition the UI into the authenticated flow.
            sessionManager.startSession(
                for: verifiedUserID,
                token: token
            )
            /// Notify presenter that verification succeeded.
            await presenter?.verificationSucceeded()

        } catch {

            /// Catch networking or decoding errors.
            ///
            /// These can occur if:
            ///
            ///     • network unavailable
            ///     • server error
            ///     • invalid JSON
            ///
            await presenter?.verificationFailed(
                message: error.localizedDescription
            )
        }
    }

    // MARK: ------------------------------------------------------------
    // MARK: Resend Code
    // MARK: ------------------------------------------------------------

    /// Requests a new verification code from the backend.
    ///
    /// This method enforces a resend cooldown
    /// to prevent spam requests.
    func resendVerification() async {

        /// Check if cooldown is active.
        if let last = lastResendTime {

            let elapsed = Date().timeIntervalSince(last)

            if elapsed < resendCooldown {

                /// Calculate remaining cooldown time.
                let remaining = Int(resendCooldown - elapsed)

                /// Inform presenter of cooldown state.
                await presenter?.resendCooldownActive(
                    secondsRemaining: remaining
                )

                return
            }
        }

        do {

            /// Call backend resend endpoint.
            ///
            /// Endpoint:
            ///
            ///     POST /auth/resend
            ///
            try await apiClient.resendVerification(
                userID: userID.rawUUID
            )

            /// Record the timestamp of this resend.
            lastResendTime = Date()

            /// Notify presenter that resend succeeded.
            await presenter?.resendSucceeded()

        } catch {

            /// Handle resend failure.
            ///
            /// Usually due to:
            ///
            ///     • rate limiting
            ///     • network failure
            ///
            await presenter?.verificationFailed(
                message: error.localizedDescription
            )
        }
    }
}

// MARK: ------------------------------------------------------------
// MARK: Presenter Output Protocol
// MARK: ------------------------------------------------------------

/// Defines the callbacks the interactor sends back to the presenter.
///
/// This separation prevents the interactor from knowing
/// anything about UI details.
protocol EmailVerificationInteractorOutput: AnyObject {

    /// Called when verification begins.
    func verificationDidStart() async

    /// Called when verification succeeds.
    func verificationSucceeded() async

    /// Called when verification fails.
    func verificationFailed(message: String) async

    /// Called when resend succeeds.
    func resendSucceeded() async

    /// Called when resend cooldown is active.
    func resendCooldownActive(secondsRemaining: Int) async
}
