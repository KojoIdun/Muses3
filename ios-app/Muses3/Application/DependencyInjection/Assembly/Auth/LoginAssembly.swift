//
//  LoginAssembly.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  Constructs the Login VIPER module.
//  This is the ONLY place where concrete dependencies are wired together.
//

import SwiftUI // Required because we return a SwiftUI View from the assembly.

// MARK: - LoginAssembly

/// Responsible for constructing and wiring the Login VIPER module.
/// Keeps construction logic out of views and out of global state.
enum LoginAssembly { // Enum-as-namespace prevents instantiation and keeps API clean.

    /// Builds the Login module.
    ///
    /// - Parameters:
    ///   - sessionManager: The global session manager instance.
    ///   - apiClient: The API client used for authentication.
    ///
    /// - Returns: A fully wired LoginView ready to render.
    static func build(
        sessionManager: any SessionManaging,
        apiClient: any APIClient,
        router: Routing,
        telemetry: InfrastructureTelemetry
    ) -> some View { // We return some View so callers don’t need to know concrete view types.

        // MARK: - Interactor

        let interactor = LoginInteractor( // Construct the interactor first because presenter depends on it.
            sessionManager: sessionManager, // Inject session manager so login can start sessions.
            apiClient: apiClient, // Inject API client so login can call backend.
            telemetry: .login(telemetry)
        )

        // MARK: - Presenter

        let presenter = LoginPresenter( // Presenter owns UI state and talks to interactor.
            interactor: interactor,
            router: router,
            telemetry: .login(telemetry)
        )

        // MARK: - View

        let view = LoginView( // View binds to presenter for state + actions.
            presenter: presenter // Inject presenter.
        )

        return view // Return fully wired module.
    }
}
