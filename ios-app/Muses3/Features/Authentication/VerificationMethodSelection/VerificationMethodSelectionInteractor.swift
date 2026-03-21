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
    private let telemetry: AuthenticationFeatureTelemetry

    weak var presenter: VerificationMethodSelectionInteractorOutput?

    init(
        userID: UserID,
        apiClient: any APIClient,
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.userID = userID
        self.apiClient = apiClient
        self.telemetry = telemetry
    }

    func startVerification(method: String) async {
        telemetry.interactorOperationStarted(flow: "verification_method_selection", operation: "start_verification", metadata: ["requested_method": method])

        let normalizedMethod = method
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))

        guard normalizedMethod == "email" || normalizedMethod == "phone" else {
            telemetry.interactorOperationFailed(flow: "verification_method_selection", operation: "start_verification", reason: "unsupported_method")
            await presenter?.verificationFailed(message: "Unsupported verification method.")
            return
        }

        do {
            try await apiClient.resendVerification(
                userID: userID.rawUUID,
                type: normalizedMethod
            )

            telemetry.interactorOperationSucceeded(
                flow: "verification_method_selection",
                operation: "start_verification",
                metadata: [
                    "user_id": userID.stringValue,
                    "verification_type": normalizedMethod,
                    "channel": normalizedMethod
                ]
            )
            await presenter?.verificationStarted(method: normalizedMethod)
        } catch {
            telemetry.interactorOperationFailed(flow: "verification_method_selection", operation: "start_verification", reason: "request_failed")
            await presenter?.verificationFailed(message: error.localizedDescription)
        }
    }
}

protocol VerificationMethodSelectionInteractorOutput: AnyObject {
    func verificationStarted(method: String) async
    func verificationFailed(message: String) async
}
