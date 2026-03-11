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

    static func build(router: any Routing) -> some View { // Returns the fully wired signup flow root view.

        let flowState = SignupFlowState() // Shared flow state must live for the lifetime of the signup flow and be observable by all signup screens.

        let tokenStore = AuthTokenStore() // Token store is required by the concrete API client constructor even though signup start itself is unauthenticated.
        let apiClient = VaporAPIClient(tokenStore: tokenStore) // Concrete networking client is built here so views and presenters stay transport-agnostic.
        let interactor = SignupInteractor(apiClient: apiClient) // Interactor owns signup business logic and outbound API calls.
        let presenter = SignupPresenter( // Presenter coordinates flow state, validation, and server draft creation.
            interactor: interactor,
            flow: flowState,
            router: router
        )

        let view = SignupFlowView( // Root signup flow view renders the current step and forwards user actions through the presenter.
            presenter: presenter
        )
        .environmentObject(flowState) // Flow state must be injected once at the root so every signup step reads the same state object.
        .environmentObject(presenter) // Presenter is injected as shared observable state so step views can call into the same business coordinator.

        return view // Return the fully wired flow root so the app router can present it.
    }
}
