//
//  PhoneVerificationAssembly.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Responsible for constructing the PhoneVerification module.
//

import Foundation // Needed for base language/runtime consistency with the rest of the feature files.
import SwiftUI // Needed because the assembly returns a SwiftUI view.

// MARK: - PhoneVerificationAssembly

enum PhoneVerificationAssembly { // Enum namespace keeps module construction scoped and avoids global free functions.

    static func build(
        userID: UserID, // Pending-verification user identity required by the interactor.
        challenge: VerificationChallengeState? = nil,
        sessionManager: SessionManaging, // Global session boundary required so successful verification can complete authenticated app state.
        apiClient: any APIClient, // Shared API boundary injected from app root so module construction does not recreate transport dependencies.
        telemetry: InfrastructureTelemetry
    ) -> some View {

        let interactor = PhoneVerificationInteractor(
            userID: userID, // Inject the pending-verification user identity because backend verification calls depend on it.
            initialChallenge: challenge,
            apiClient: apiClient, // Inject the concrete networking client that satisfies the feature's API boundary needs.
            sessionManager: sessionManager, // Inject the shared session boundary so successful verification can establish authenticated app state.
            telemetry: .phoneVerification(telemetry)
        )

        let presenter = PhoneVerificationPresenter(
            interactor: interactor, // Inject the interactor so presenter can delegate verification and resend actions properly.
            initialChallenge: challenge,
            telemetry: .phoneVerification(telemetry)
        )

        interactor.presenter = presenter // Wire interactor outputs into the presenter so async results update observable presentation state.

        let view = PhoneVerificationView(
            presenter: presenter // Inject the observable presenter so the SwiftUI view renders presenter-owned state.
        )

        return view // Return the fully wired SwiftUI module ready for routing/presentation.
    }
}
