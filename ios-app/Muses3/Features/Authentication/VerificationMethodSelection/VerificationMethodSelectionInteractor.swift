//
//  VerificationMethodSelectionInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import Foundation

protocol VerificationMethodSelectionInteracting: AnyObject {
    func startVerification(method: String) async
}

final class VerificationMethodSelectionInteractor: VerificationMethodSelectionInteracting {

    private let apiClient: any APIClient
    private let userID: UserID

    weak var presenter: VerificationMethodSelectionInteractorOutput?

    init(
        userID: UserID,
        apiClient: any APIClient
    ) {
        self.userID = userID
        self.apiClient = apiClient
    }

    func startVerification(method: String) async {

        let normalizedMethod = method
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))

        guard normalizedMethod == "email" || normalizedMethod == "phone" else {
            await presenter?.verificationFailed(message: "Unsupported verification method.")
            return
        }

        do {
            try await apiClient.resendVerification(
                userID: userID.rawUUID,
                type: normalizedMethod
            )

            await presenter?.verificationStarted(method: normalizedMethod)
        } catch {
            await presenter?.verificationFailed(message: error.localizedDescription)
        }
    }
}

protocol VerificationMethodSelectionInteractorOutput: AnyObject {
    func verificationStarted(method: String) async
    func verificationFailed(message: String) async
}

