import SwiftUI

enum VerificationMethodSelectionAssembly {

    static func build(
        userID: UserID,
        methods: [String],
        router: any Routing,
        apiClient: any APIClient
    ) -> some View {

        let interactor = VerificationMethodSelectionInteractor(
            userID: userID,
            apiClient: apiClient
        )

        let presenter = VerificationMethodSelectionPresenter(
            interactor: interactor,
            router: router,
            userID: userID
        )

        interactor.presenter = presenter

        let view = VerificationMethodSelectionView(
            presenter: presenter
        )

        return view
    }
}
