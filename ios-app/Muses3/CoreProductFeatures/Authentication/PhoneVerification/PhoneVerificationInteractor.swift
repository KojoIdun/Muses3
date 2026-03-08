//
//  PhoneVerificationInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Interactor for phone verification.
//  Owns backend calls, local resend cooldown behavior,
//  and session start after successful verification.
//

import Foundation // Required for async work, Date, and TimeInterval used by resend cooldown logic.

// MARK: - PhoneVerificationInteracting

protocol PhoneVerificationInteracting: AnyObject { // AnyObject keeps the dependency reference-based and aligned with the rest of the VIPER graph.
    func confirmVerification(code: PhoneVerificationEntity.VerifiedCode) async // Confirms the validated phone verification code against the backend.
    func resendVerification() async // Requests a fresh phone verification code while respecting cooldown rules.
}

// MARK: - PhoneVerificationInteractor

final class PhoneVerificationInteractor: PhoneVerificationInteracting { // Final prevents subclassing and keeps the module behavior predictable.

    // MARK: - Dependencies

    private let apiClient: any APIClient // Abstract networking boundary used for verification and resend calls.
    private let sessionManager: any SessionManaging // Session manager is needed so a successful verification can establish authenticated app state.
    private let userID: UserID // Pending-verification user identity required by the backend.

    weak var presenter: PhoneVerificationInteractorOutput? // Weak output reference avoids retain cycles between interactor and presenter.

    // MARK: - Cooldown State

    private var lastResendTime: Date? // Tracks the last successful resend so repeated taps can be throttled locally before hitting the server.
    private let resendCooldown: TimeInterval = 30 // Must remain aligned with backend resend rules so local UX and server enforcement feel consistent.

    // MARK: - Init

    init( // Dependency-injection initializer keeps the module testable and avoids hidden globals.
        userID: UserID, // Inject the verified user's identity because verify and resend both depend on it.
        apiClient: any APIClient, // Inject the abstract API boundary so tests can swap in mocks.
        sessionManager: any SessionManaging // Inject the session manager so successful verification can start a session.
    ) {
        self.userID = userID // Store the user identity because all backend verification calls need it.
        self.apiClient = apiClient // Store the API client because this interactor delegates network work through it.
        self.sessionManager = sessionManager // Store the session manager because verified auth completion must update global session state.
    }

    // MARK: - Confirm Verification

    func confirmVerification(code: PhoneVerificationEntity.VerifiedCode) async { // Called by the presenter after local validation succeeds.

        await presenter?.verificationDidStart() // Notify the presenter immediately so the UI can show loading.

        do {
            let response = try await apiClient.confirmVerification( // Submit the verification code to the backend using the shared channel-aware API.
                userID: userID.rawUUID, // Pass the strongly typed user ID as the UUID the backend expects.
                code: code.value, // Pass the already-validated 6-digit code to avoid duplicate low-level validation here.
                type: "phone" // Explicitly bind this module to the phone verification channel.
            )

            guard let token = response.token else { // Verification success must return a token because successful verification completes login.
                await presenter?.verificationFailed(message: "Verification succeeded but no session token was returned.") // Fail safely instead of entering inconsistent auth state.
                return // Stop here because session startup cannot continue without a valid token.
            }

            guard let verifiedUserID = UserID(response.userId) else { // Convert the backend UUID into the app’s strong UserID type.
                await presenter?.verificationFailed(message: "Invalid user identifier.") // Fail safely if the server returned malformed identity data.
                return // Stop here because session creation depends on valid typed identity.
            }

            sessionManager.startSession( // Start the authenticated app session after backend verification fully succeeded.
                for: verifiedUserID, // Use the strongly typed user identifier to keep session state consistent.
                token: token // Store the backend-issued session token because future authenticated calls depend on it.
            )

            await presenter?.verificationSucceeded() // Tell the presenter verification completed so the UI can transition out of this screen.
        } catch {
            await presenter?.verificationFailed(message: error.localizedDescription) // Surface backend/network/decoding failures back to the presenter for user messaging.
        }
    }

    // MARK: - Resend Verification

    func resendVerification() async { // Called by the presenter when the user taps the resend action.

        if let last = lastResendTime { // Check whether a successful resend happened recently.
            let elapsed = Date().timeIntervalSince(last) // Compute elapsed time so the local cooldown can be enforced immediately.
            if elapsed < resendCooldown { // Prevent rapid repeated requests while still inside the cooldown window.
                let remaining = Int(resendCooldown - elapsed) // Compute the whole-second remainder so the UI can display a countdown.
                await presenter?.resendCooldownActive(secondsRemaining: remaining) // Inform the presenter that resend is currently blocked by cooldown.
                return // Stop here because another resend should not be attempted yet.
            }
        }

        do {
            try await apiClient.resendVerification( // Request a fresh code using the same shared channel-aware API boundary.
                userID: userID.rawUUID, // Pass the backend-facing UUID for the user whose verification is pending.
                type: "phone" // Explicitly bind this resend request to the phone verification channel.
            )

            lastResendTime = Date() // Record the successful resend time so future taps can respect local cooldown immediately.
            await presenter?.resendSucceeded() // Notify the presenter so the UI can show success feedback.
        } catch {
            await presenter?.verificationFailed(message: error.localizedDescription) // Surface resend failures through the existing error path for consistent UX.
        }
    }
}

// MARK: - PhoneVerificationInteractorOutput

protocol PhoneVerificationInteractorOutput: AnyObject { // Presenter output contract keeps the interactor decoupled from concrete UI types.
    func verificationDidStart() async // Called when verification begins so the presenter can show loading.
    func verificationSucceeded() async // Called when verification succeeds so the presenter can update the UI.
    func verificationFailed(message: String) async // Called when verification or resend fails so the presenter can show an error.
    func resendSucceeded() async // Called when resend succeeds so the presenter can show confirmation.
    func resendCooldownActive(secondsRemaining: Int) async // Called when resend is locally throttled so the presenter can show remaining time.
}
