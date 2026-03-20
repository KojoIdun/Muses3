import SwiftUI

enum VerificationMethodSelectionAssembly {

    static func build(
        userID: UserID,
        methods: [String],
        router: any Routing,
        apiClient: any APIClient,
        telemetry: InfrastructureTelemetry
    ) -> some View {

        let interactor = VerificationMethodSelectionInteractor(
            userID: userID,
            apiClient: apiClient,
            telemetry: .verificationMethodSelection(telemetry)
        )

        let presenter = VerificationMethodSelectionPresenter(
            interactor: interactor,
            router: router,
            userID: userID,
            telemetry: .verificationMethodSelection(telemetry)
        )

        interactor.presenter = presenter

        let view = VerificationMethodSelectionView(
            presenter: presenter
        )

        return view
    }
}
