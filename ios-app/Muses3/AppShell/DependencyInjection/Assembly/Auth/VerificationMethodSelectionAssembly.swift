import SwiftUI

enum VerificationMethodSelectionAssembly {

    static func build(
        userID: UserID,
        methods: [String],
        router: Routing,              // router must be injected
        sessionManager: SessionManaging,
        tokenStore: AuthTokenStore
    ) -> some View {

        // API client used by the interactor to call the backend
        let apiClient = VaporAPIClient(
            tokenStore: tokenStore
        )

        // Interactor performs verification-start requests
        let interactor = VerificationMethodSelectionInteractor(
            userID: userID,
            apiClient: apiClient
        )

        // Presenter coordinates UI events, interactor responses, and navigation
        let presenter = VerificationMethodSelectionPresenter(
            interactor: interactor,
            router: router,   // use injected router
            userID: userID
        )

        // SwiftUI view
        let view = VerificationMethodSelectionView(
            presenter: presenter
        )

        // Wire VIPER references
        presenter.view = view
        interactor.presenter = presenter

        return view
    }
}
