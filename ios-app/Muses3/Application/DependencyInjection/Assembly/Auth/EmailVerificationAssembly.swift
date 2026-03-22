//
//  EmailVerificationAssembly.swift
//  Muses3
//
//  Created by Kojo on 3/6/26.
//
//  Responsible for constructing the Email Verification module.
//  This file wires together View → Presenter → Interactor → APIClient
//  so that the module has all required dependencies injected.
//

import Foundation
import SwiftUI

enum EmailVerificationAssembly { // Namespace container so we avoid polluting the global type space.

    /// Builds the Email Verification module.
    ///
    /// This function constructs all module components and wires their dependencies.
    /// It returns the SwiftUI view ready to present in the navigation stack.
    static func build(
        userID: UserID,
        challenge: VerificationChallengeState? = nil,
        sessionManager: SessionManaging,
        apiClient: any APIClient,
        telemetry: InfrastructureTelemetry
    ) -> some View {

        // MARK: Interactor

        // Interactor handles business logic and communicates with backend.
        let interactor = EmailVerificationInteractor(
            userID: userID,
            initialChallenge: challenge,
            apiClient: apiClient,
            sessionManager: sessionManager,
            telemetry: .emailVerification(telemetry)
        )

        // MARK: Presenter

        // Presenter coordinates between the SwiftUI view and the interactor.
        // In SwiftUI, the presenter should expose observable state instead of
        // holding an imperative reference to a struct view.
        let presenter = EmailVerificationPresenter(
            interactor: interactor,
            initialChallenge: challenge,
            telemetry: .emailVerification(telemetry)
        )

        // MARK: VIPER Wiring

        // Connect Interactor → Presenter.
        // The interactor reports async results back into the presenter.
        interactor.presenter = presenter

        // MARK: View

        // SwiftUI View renders presenter-owned observable state
        // and forwards user actions back to the presenter.
        let view = EmailVerificationView(
            presenter: presenter
        )

        return view
    }
}
