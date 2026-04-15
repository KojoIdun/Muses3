//
//  SignupAssembly.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//
//  Responsible for constructing the shared signup flow objects.
//
//  This assembly now builds:
//  - SignupFlowState
//  - VaporAPIClient
//  - SignupInteractor
//  - SignupPresenter
//  - SignupFlowView
//
//  The goal is to keep object creation out of views and preserve
//  the architecture boundary where assemblies own dependency wiring.
//

import SwiftUI // Needed because the assembly returns a SwiftUI view and constructs the flow root.

enum SignupAssembly { // Enum namespace avoids accidental instantiation and keeps assembly API clean.

    struct Module { // Retained signup module graph keeps flow objects stable across root view redraws.
        let flowState: SignupFlowState
        let presenter: SignupPresenter
    }

    static func makeModule(
        router: any Routing,
        apiClient: any APIClient,
        sessionManager: any SessionManaging,
        telemetry: InfrastructureTelemetry
    ) -> Module { // Builds and returns the retained signup graph without constructing a view yet.

        let flowState = SignupFlowState() // Shared flow state must live for the lifetime of the signup flow and be observable by all signup screens.
        let interactor = SignupInteractor(apiClient: apiClient, telemetry: .signup(telemetry)) // Interactor owns signup business logic and outbound API calls.
        let presenter = SignupPresenter( // Presenter coordinates flow state, validation, and server draft creation.
            interactor: interactor,
            flow: flowState,
            router: router,
            telemetry: .signup(telemetry)
        )

        // Wire signup completion to automatic session start so AppCoordinator routes
        // directly to the home feed without requiring a separate login step.
        presenter.onSignupCompleted = { [weak sessionManager] userID, accessToken, expiresAt, refreshToken, _ in
            sessionManager?.startSession(for: userID, token: accessToken, issuedAt: Date(), expiresAt: expiresAt)
            if let refreshToken, refreshToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                sessionManager?.tokenStore.saveRefreshToken(refreshToken)
            }
        }

        return Module(flowState: flowState, presenter: presenter)
    }

    static func build(module: Module) -> some View { // Returns the fully wired signup flow root view from a retained module graph.

        let view = SignupFlowView( // Root signup flow view renders the current step and forwards user actions through the presenter.
            presenter: module.presenter
        )
        .environmentObject(module.flowState) // Flow state must be injected once at the root so every signup step reads the same state object.
        .environmentObject(module.presenter) // Presenter is injected as shared observable state so step views can call into the same business coordinator.

        return view // Return the fully wired flow root so the app router can present it.
    }
}
