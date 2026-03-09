//
//  VerificationMethodSelectionPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import Foundation
import Combine

protocol VerificationMethodSelectionPresenting {
    func selectEmail()
    func selectPhone()
}

@MainActor
final class VerificationMethodSelectionPresenter: ObservableObject, VerificationMethodSelectionPresenting {

    @Published var errorMessage: String?
    @Published var isLoading: Bool = false

    private let interactor: VerificationMethodSelectionInteracting
    private let router: any Routing
    private let userID: UserID

    init(
        interactor: VerificationMethodSelectionInteracting,
        router: any Routing,
        userID: UserID
    ) {
        self.interactor = interactor
        self.router = router
        self.userID = userID
    }

    func selectEmail() {
        errorMessage = nil
        isLoading = true

        Task {
            await interactor.startVerification(method: "email")
        }
    }

    func selectPhone() {
        errorMessage = nil
        isLoading = true

        Task {
            await interactor.startVerification(method: "phone")
        }
    }
}

extension VerificationMethodSelectionPresenter: VerificationMethodSelectionInteractorOutput {

    func verificationStarted(method: String) async {
        await MainActor.run {
            isLoading = false

            if method == "phone" {
                router.push(.phoneVerification(userID: userID))
            } else {
                router.push(.emailVerification(userID: userID))
            }
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            isLoading = false
            errorMessage = message
        }
    }
}
