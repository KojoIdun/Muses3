//
//  VerificationMethodSelectionPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import Foundation

protocol VerificationMethodSelectionPresenting {
    func selectEmail()
    func selectPhone()
}

protocol VerificationMethodSelectionViewInterface {
    func showError(_ message: String)
}

final class VerificationMethodSelectionPresenter: VerificationMethodSelectionPresenting {

    private let interactor: VerificationMethodSelectionInteracting
    private let router: Routing
    private let userID: UserID

    var view: VerificationMethodSelectionViewInterface?

    init(
        interactor: VerificationMethodSelectionInteracting,
        router: Routing,
        userID: UserID
    ) {
        self.interactor = interactor
        self.router = router
        self.userID = userID
    }

    func selectEmail() {
        Task {
            await interactor.startVerification(method: "email")
        }
    }

    func selectPhone() {
        Task {
            await interactor.startVerification(method: "phone")
        }
    }
}

extension VerificationMethodSelectionPresenter: VerificationMethodSelectionInteractorOutput {

    func verificationStarted(method: String) async {

        await MainActor.run {

            if method == "phone" {
                router.push(.phoneVerification(userID: userID))
            } else {
                router.push(.emailVerification(userID: userID))
            }

        }

    }

    func verificationFailed(message: String) async {

        await MainActor.run {
            view?.showError(message)
        }

    }

}
