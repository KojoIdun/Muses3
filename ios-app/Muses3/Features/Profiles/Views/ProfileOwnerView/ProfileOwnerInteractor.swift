//
//  ProfileOwnerInteractor.swift
//  Muses3
//
//  Business logic for the profile owner screen.
//  Owns all network calls, error classification, and domain mapping.
//  Does not touch UIKit or SwiftUI — purely data + rules.
//

import Foundation

/// Owns all business logic for the profile owner screen.
///
/// Responsibilities:
/// - Fetch the owner profile from the network.
/// - Map the DTO to the domain snapshot.
/// - Classify errors into user-facing ProfileOwnerError values.
/// - Emit structured telemetry for every operation.
///
/// The presenter calls into the interactor and reacts to the results.
/// The interactor never reads or writes to view state directly.
final class ProfileOwnerInteractor {

    // MARK: - Dependencies

    private let userID: UserID
    private let apiClient: any ProfileAPIClient
    private let telemetry: InfrastructureTelemetry
    private let errorClassifier = AppErrorClassifier()

    // MARK: - Init

    init(
        userID: UserID,
        apiClient: any ProfileAPIClient,
        telemetry: InfrastructureTelemetry
    ) {
        self.userID = userID
        self.apiClient = apiClient
        self.telemetry = telemetry
    }

    // MARK: - Fetch

    /// Fetches the owner profile and returns the mapped domain snapshot.
    ///
    /// - Returns: `ProfileOwnerSnapshot` on success.
    /// - Throws: `ProfileOwnerError` on failure.
    func fetchOwnerProfile() async throws -> ProfileOwnerSnapshot {
        await telemetry.track(
            ObservabilityCatalog.Profile.ownerViewLoadStarted,
            type: .userAction,
            featureArea: .profilesSocialGraph,
            metadata: ["user_id": userID.stringValue],
            outcome: "started"
        )

        do {
            let dto = try await apiClient.fetchOwnerProfile(userID: userID)
            let snapshot = ProfileOwnerSnapshot(from: dto)

            await telemetry.track(
                ObservabilityCatalog.Profile.ownerViewLoadSucceeded,
                type: .stateTransition,
                featureArea: .profilesSocialGraph,
                metadata: [
                    "user_id": userID.stringValue,
                    "account_type": snapshot.accountType?.rawValue ?? "none"
                ],
                outcome: "succeeded"
            )

            return snapshot

        } catch let appError as AppError {
            await telemetry.track(
                ObservabilityCatalog.Profile.ownerViewLoadFailed,
                type: .stateTransition,
                featureArea: .profilesSocialGraph,
                severity: appError.severity,
                metadata: [
                    "user_id": userID.stringValue,
                    "error_code": appError.code.rawValue,
                    "error_category": appError.category.rawValue
                ],
                outcome: "failed"
            )
            throw ProfileOwnerError.from(appError)

        } catch {
            let appError = errorClassifier.classify(error)
            await telemetry.track(
                ObservabilityCatalog.Profile.ownerViewLoadFailed,
                type: .stateTransition,
                featureArea: .profilesSocialGraph,
                severity: appError.severity,
                metadata: ["user_id": userID.stringValue, "error": String(describing: error)],
                outcome: "failed"
            )
            throw ProfileOwnerError.from(appError)
        }
    }
}
