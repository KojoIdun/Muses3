//
//  PhoneVerificationAssembly.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

//
//  PhoneVerificationAssembly.swift
//  Muses3
//
//  Responsible for constructing the PhoneVerification VIPER module.
//

import Foundation // Needed for basic Swift types and file consistency.
import SwiftUI // Needed because the assembly returns a SwiftUI view.

// MARK: - PhoneVerificationAssembly

enum PhoneVerificationAssembly { // Enum namespace avoids polluting the global type space with free functions.

    static func build( // Builds and wires the full PhoneVerification module.
        userID: UserID, // Pending-verification user identity required by the interactor.
        sessionManager: SessionManaging, // Global session manager required so successful verification can complete authenticated app state.
        tokenStore: AuthTokenStore // Token store required by VaporAPIClient construction to match the existing email assembly pattern.
    ) -> some View {

        let apiClient = VaporAPIClient( // Construct the concrete API client used by this module for backend communication.
            tokenStore: tokenStore // Inject token store so the networking client remains consistent with the rest of the app assembly pattern.
        )

        let interactor = PhoneVerificationInteractor( // Construct the interactor that owns backend verification, resend, and session completion.
            userID: userID, // Inject the pending-verification user identity because backend calls depend on it.
            apiClient: apiClient, // Inject the abstracted networking boundary through its concrete implementation.
            sessionManager: sessionManager // Inject session manager so successful verification can establish the authenticated app session.
        )

        let presenter = PhoneVerificationPresenter( // Construct the presenter that translates user actions and interactor outputs into UI updates.
            interactor: interactor // Inject the interactor so presenter can delegate business-flow work to it.
        )

        let view = PhoneVerificationView( // Construct the SwiftUI screen that renders the phone verification UI.
            presenter: presenter // Inject the presenter so the view remains passive and forwards events upward.
        )

        presenter.view = view // Wire presenter to view so presenter can drive loading, errors, success, and cooldown state.
        interactor.presenter = presenter // Wire interactor to presenter so backend outcomes can be translated into UI updates.

        return view // Return the fully wired SwiftUI module ready for routing/presentation.
    }
}
