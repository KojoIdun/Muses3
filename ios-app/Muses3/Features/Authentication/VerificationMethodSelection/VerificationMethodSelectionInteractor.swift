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
        telemetry.verificationRequested(
            flow: "verification_method_selection",
            operation: "start_verification",
            channel: method,
            userID: userID
        )

        let normalizedMethod = method
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))

        guard normalizedMethod == "email" || normalizedMethod == "phone" else {
            telemetry.verificationRequestFailed(
                flow: "verification_method_selection",
                operation: "start_verification",
                channel: normalizedMethod,
                reason: "unsupported_method",
                userID: userID
            )
            await presenter?.verificationFailed(message: "Unsupported verification method.")
            return
        }

        do {
            let response = try await apiClient.resendVerification(
                userID: userID.rawUUID,
                type: normalizedMethod
            )

            let backendChannel = response.channel
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased(with: Locale(identifier: "en_US_POSIX"))

            guard backendChannel == "email" || backendChannel == "phone" else {
                telemetry.verificationRequestFailed(
                    flow: "verification_method_selection",
                    operation: "start_verification",
                    channel: normalizedMethod,
                    reason: "unsupported_backend_channel",
                    userID: userID
                )
                await presenter?.verificationFailed(message: "Unsupported verification method.")
                return
            }

            telemetry.verificationRequestSucceeded(
                flow: "verification_method_selection",
                operation: "start_verification",
                channel: backendChannel,
                userID: userID,
                metadata: AuthenticationTelemetryResponseMetadata.verificationResend(from: response).merging(["verification_type": backendChannel], uniquingKeysWith: { _, new in new })
            )
            await presenter?.verificationStarted(
                method: backendChannel,
                challenge: VerificationChallengeState(
                    channel: backendChannel,
                    expiresAt: response.expiresAt,
                    resendAvailableAt: response.resendAvailableAt
                )
            )
        } catch {
            telemetry.verificationRequestFailed(
                flow: "verification_method_selection",
                operation: "start_verification",
                channel: normalizedMethod,
                reason: "request_failed",
                userID: userID
            )
            await presenter?.verificationFailed(message: mapVerificationStartError(error))
        }
    }

    private func mapVerificationStartError(_ error: Error) -> String {
        if let appError = error as? AppError {
            let message = appError.message.trimmingCharacters(in: .whitespacesAndNewlines)
            return message.isEmpty ? "Unable to start verification right now. Please try again." : message
        }

        if let apiError = error as? APIClientError {
            switch apiError {
            case .invalidInput(let reason), .unauthorized(let reason), .server(_, let reason):
                let message = reason.trimmingCharacters(in: .whitespacesAndNewlines)
                return message.isEmpty ? "Unable to start verification right now. Please try again." : message
            case .transport:
                return "Network unavailable. Check your connection and try again."
            case .decoding:
                return "App and server are out of sync. Please try again."
            }
        }

        return "Unable to start verification right now. Please try again."
    }
}

protocol VerificationMethodSelectionInteractorOutput: AnyObject {
    func verificationStarted(method: String, challenge: VerificationChallengeState) async
    func verificationFailed(message: String) async
}
