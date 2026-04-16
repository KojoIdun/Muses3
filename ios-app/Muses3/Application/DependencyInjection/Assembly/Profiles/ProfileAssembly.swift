//
//  ProfileAssembly.swift
//  Muses3
//
//  Wires the Profile Owner VIPER stack and returns a fully-configured view.
//
//  Follows the same enum-namespace pattern as SignupAssembly:
//  - `build(...)` is the single entry point — callers don't touch internals.
//  - A private coordinator view (`ProfileOwnerCoordinatorView`) hosts
//    @StateObject for each VIPER layer so their lifetimes are tied to
//    SwiftUI's view identity, not to the caller's scope.
//
//  Usage:
//    ProfileAssembly.build(
//        userID: userID,
//        profileAPIClient: profileAPIClient,
//        telemetry: telemetry
//    )
//

import SwiftUI

enum ProfileAssembly {

    /// Builds and returns the fully-wired profile owner view.
    ///
    /// - Parameters:
    ///   - userID: The authenticated owner's user ID.
    ///   - profileAPIClient: Network boundary for profile operations.
    ///   - telemetry: Shared infrastructure telemetry.
    static func build(
        userID: UserID,
        profileAPIClient: any ProfileAPIClient,
        telemetry: InfrastructureTelemetry
    ) -> some View {
        ProfileOwnerCoordinatorView(
            userID: userID,
            profileAPIClient: profileAPIClient,
            telemetry: telemetry
        )
    }
}

// MARK: - Coordinator view

/// Private view that owns the VIPER stack lifetime via @StateObject.
///
/// Using a dedicated coordinator view ensures the interactor, presenter,
/// and router are created exactly once when this view enters the hierarchy
/// and released when it leaves — matching SwiftUI's structural identity rules.
private struct ProfileOwnerCoordinatorView: View {

    // Stored as let so they survive view struct re-creation
    // (SwiftUI copies value types on every re-render but @StateObject
    // inside retains the wrappedValue across renders).
    let userID: UserID
    let profileAPIClient: any ProfileAPIClient
    let telemetry: InfrastructureTelemetry

    @StateObject private var viewState: ProfileOwnerViewState
    @StateObject private var presenter: ProfileOwnerPresenter
    @StateObject private var router: ProfileOwnerRouter

    init(
        userID: UserID,
        profileAPIClient: any ProfileAPIClient,
        telemetry: InfrastructureTelemetry
    ) {
        self.userID = userID
        self.profileAPIClient = profileAPIClient
        self.telemetry = telemetry

        // Build the VIPER graph and wrap each ObservableObject in @StateObject.
        let router    = ProfileOwnerRouter()
        let viewState = ProfileOwnerViewState()
        let interactor = ProfileOwnerInteractor(
            userID: userID,
            apiClient: profileAPIClient,
            telemetry: telemetry
        )
        let presenter = ProfileOwnerPresenter(
            interactor: interactor,
            viewState: viewState,
            router: router,
            telemetry: telemetry
        )

        _viewState  = StateObject(wrappedValue: viewState)
        _presenter  = StateObject(wrappedValue: presenter)
        _router     = StateObject(wrappedValue: router)
    }

    var body: some View {
        ProfileOwnerView()
            .environmentObject(viewState)
            .environmentObject(presenter)
            .environmentObject(router)
    }
}
