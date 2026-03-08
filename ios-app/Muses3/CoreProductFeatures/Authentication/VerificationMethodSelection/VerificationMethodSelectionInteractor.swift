//
//  VerificationMethodSelectionInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import Foundation

protocol VerificationMethodSelectionInteracting {
    func startVerification(method: String) async
}

final class VerificationMethodSelectionInteractor: VerificationMethodSelectionInteracting {

    private let apiClient: any APIClient
    private let userID: UserID

    weak var presenter: VerificationMethodSelectionInteractorOutput?

    init(userID: UserID, apiClient: any APIClient) {
        self.userID = userID
        self.apiClient = apiClient
    }

    func startVerification(method: String) async {

        do {

            try await apiClient.resendVerification(
                userID: userID.rawUUID,
                type: method
            )

            await presenter?.verificationStarted(method: method)

        } catch {

            await presenter?.verificationFailed(message: error.localizedDescription)

        }

    }

}

protocol VerificationMethodSelectionInteractorOutput: AnyObject {
    func verificationStarted(method: String) async
    func verificationFailed(message: String) async
}
