//
//  AppRootView.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import SwiftUI

public struct AppRootView: View {
    @StateObject private var rootState: AppRootState
    @ObservedObject private var router: AppRouter

    public init(rootState: AppRootState) {
        _rootState = StateObject(wrappedValue: rootState)
        _router = ObservedObject(wrappedValue: rootState.router)
    }

    public var body: some View {
        NavigationStack(path: bindingPath) {
            rootDestinationView()
                .navigationDestination(for: AppRoute.self) { route in
                    destinationView(for: route)
                }
        }
    }

    private var bindingPath: Binding<[AppRoute]> {
        Binding(
            get: { router.path },
            set: { router.path = $0 }
        )
    }

    @ViewBuilder
    private func rootDestinationView() -> some View {
        destinationView(for: router.root)
    }

    @ViewBuilder
    private func trackedScreen<Content: View>(_ name: String, @ViewBuilder content: () -> Content) -> some View {
        content()
            .task {
                let telemetry = InfrastructureTelemetry(analytics: rootState.observability.analytics, diagnostics: rootState.observability.diagnostics)
                await telemetry.track(ObservabilityCatalog.Navigation.screenShown, type: .screenView, featureArea: .platformCore, metadata: ["screen": name], outcome: "shown")
            }
    }

    @ViewBuilder
    private func destinationView(for route: AppRoute) -> some View {
        switch route {
        case .login:
            trackedScreen("login") {
                LoginAssembly.build(
                    sessionManager: rootState.sessionManager,
                    apiClient: rootState.authAPIClient,
                    router: router,
                    telemetry: rootState.infrastructureTelemetry
                )
            }
        case .home(let userID):
            trackedScreen("home") {
                HomeHubView(
                    userID: userID,
                    router: router,
                    telemetry: rootState.infrastructureTelemetry
                )
            }
        case .profile(let userID):
            trackedScreen("profile") {
                Text("Profile Placeholder for \(userID.stringValue)")
            }
        case .feed(let userID):
            trackedScreen("feed") {
                FeedPlaceholderView(userID: userID, telemetry: rootState.infrastructureTelemetry)
            }
        case .explore(let userID):
            trackedScreen("explore") {
                ExplorePlaceholderView(userID: userID, telemetry: rootState.infrastructureTelemetry)
            }
        case .messages(let userID):
            trackedScreen("messages") {
                MessagingPlaceholderView(userID: userID, telemetry: rootState.infrastructureTelemetry)
            }
        case .creatorStore(let userID):
            trackedScreen("creator_store") {
                CreatorStorePlaceholderView(userID: userID, telemetry: rootState.infrastructureTelemetry)
            }
        case .emailVerification(let userID, let challenge):
            trackedScreen("email_verification") {
                EmailVerificationAssembly.build(
                    userID: userID,
                    challenge: challenge,
                    sessionManager: rootState.sessionManager,
                    apiClient: rootState.authAPIClient,
                    telemetry: rootState.infrastructureTelemetry
                )
            }
        case .phoneVerification(let userID, let challenge):
            trackedScreen("phone_verification") {
                PhoneVerificationAssembly.build(
                    userID: userID,
                    challenge: challenge,
                    sessionManager: rootState.sessionManager,
                    apiClient: rootState.authAPIClient,
                    telemetry: rootState.infrastructureTelemetry
                )
            }
        case .verificationMethodSelection(let userID, let methods):
            trackedScreen("verification_method_selection") {
                VerificationMethodSelectionAssembly.build(
                    userID: userID,
                    methods: methods,
                    router: router,
                    apiClient: rootState.authAPIClient,
                    telemetry: rootState.infrastructureTelemetry
                )
            }
        case .signupBirthday:
            trackedScreen("signup_birthday") {
                SignupAssembly.build(module: rootState.signupModule)
            }
        case .forgotPasswordPlaceholder:
            trackedScreen("forgot_password") {
                Text("Forgot Password placeholder view")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
    }
}
