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
    @ObservedObject private var signupPresenter: SignupPresenter

    public init(rootState: AppRootState) {
        _rootState = StateObject(wrappedValue: rootState)
        _router = ObservedObject(wrappedValue: rootState.router)
        _signupPresenter = ObservedObject(wrappedValue: rootState.signupModule.presenter)
    }

    public var body: some View {
        NavigationStack(path: bindingPath) {
            rootDestinationView()
                .navigationDestination(for: AppRoute.self) { route in
                    destinationView(for: route)
                }
        }
        .alert("Signup", isPresented: Binding(
            get: { signupPresenter.recoveryMessage != nil },
            set: { if !$0 { signupPresenter.recoveryMessage = nil } }
        )) {
            if signupPresenter.canRetryRecovery {
                Button("Try again") { Task { await signupPresenter.restoreSignupDraft() } }
            }
            if signupPresenter.canStartSignupOver {
                Button("Start over", role: .destructive) { signupPresenter.startSignupOver() }
            }
            if signupPresenter.canRetryRecovery || signupPresenter.canStartSignupOver {
                Button("Dismiss", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: {
            Text(signupPresenter.recoveryMessage ?? "")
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
        case .landing:
            trackedScreen("landing") {
                LandingView(
                    onTapGetStarted: { Task { await signupPresenter.openSignup() } },
                    onTapLogin: { router.push(.login) }
                )
            }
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
                MainTabCoordinator.makeShell(
                    userID: userID,
                    sessionManager: rootState.sessionManager,
                    apiClient: rootState.authAPIClient,
                    profileAPIClient: rootState.profileAPIClient,
                    telemetry: rootState.infrastructureTelemetry
                )
            }
        case .profile(let userID):
            // Full-screen profile route (deep links, push notifications).
            // The owner check (viewer == target) is enforced server-side.
            trackedScreen("profile") {
                ProfileAssembly.build(
                    userID: userID,
                    profileAPIClient: rootState.profileAPIClient,
                    telemetry: rootState.infrastructureTelemetry
                )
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
