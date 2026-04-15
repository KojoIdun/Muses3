//
//  Muses3App.swift
//  Muses3
//
//  Created by Kojo  on 1/8/26.
//

import SwiftUI
import Combine
import UIKit
@main
struct Muses3App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    // MARK: - Root Graph

    /// The single, long-lived root state for the entire app.
    ///
    /// Stored here so:
    /// - It is created exactly once.
    /// - It survives SwiftUI view reloads.
    /// - SessionManager / Router / Coordinator lifetimes are stable.
    ///
    /// This prevents subtle bugs where coordinators deallocate.
    private let rootState: AppRootState
    private let sessionBootstrapService: SessionBootstrapService
    private let lifecycleManager: AppLifecycleManager
    @StateObject private var themeManager: ThemeManager
    @State private var hasBootstrappedSession = false

    // MARK: - Init

    /// Initializes the app and builds the minimal dependency graph
    /// required for the vertical login slice.
    init() {
        _themeManager = StateObject(wrappedValue: ThemeManager())
        let dependencies = DependencyContainer()
        let infrastructureTelemetry = InfrastructureTelemetry(analytics: dependencies.observability.analytics, diagnostics: dependencies.observability.diagnostics)
        let sharedAuthTokenStore = AuthTokenStore() // Create one shared auth token store so session and networking read/write the same persisted token.
        /// Construct the concrete session manager.
        /// This is the runtime auth state engine.
        let sessionManager = SessionManager(tokenStore: sharedAuthTokenStore, initialSession: nil, telemetry: infrastructureTelemetry)
        /// Construct the concrete router.
        /// This owns the navigation stack path.
        let router = AppRouter(telemetry: infrastructureTelemetry)
        /// Set an initial root route.
        /// Even though coordinator will also set it,
        /// we initialize deterministically to avoid empty-path edge cases.
        router.setRoot(.landing)
        /// Construct the global AppRootState.
        /// This retains the coordinator which bridges session → router.
        self.rootState = AppRootState(
            sessionManager: sessionManager,
            router: router,
            authTokenStore: sharedAuthTokenStore,
            observability: dependencies.observability
        )
        self.sessionBootstrapService = SessionBootstrapService(
            sessionManager: sessionManager,
            tokenStore: sharedAuthTokenStore,
            telemetry: infrastructureTelemetry
        )
        // Reuse the API client already wired inside AppRootState so there is
        // exactly one VaporAPIClient instance with the correct auth-failure
        // callback for the whole app lifetime.
        let pendingLogoutService = PendingLogoutService(
            tokenStore: sharedAuthTokenStore,
            apiClient: rootState.authAPIClient
        )
        self.lifecycleManager = AppLifecycleManager(
            sessionManager: sessionManager,
            bootstrapService: sessionBootstrapService,
            pendingLogoutService: pendingLogoutService,
            tokenRefreshService: rootState.tokenRefreshService,
            pushNotificationService: rootState.pushNotificationService,
            versionGateService: AppVersionGateService(),
            telemetry: infrastructureTelemetry
        )
    }

    // MARK: - Scene

    var body: some Scene {
        WindowGroup {

            /// Inject the already-constructed rootState.
            /// AppRootView requires this parameter by design.
            AppRootView(rootState: rootState)
                .environment(\.theme, themeManager.theme)
                .environmentObject(themeManager)
                .task {
                    await rootState.observability.lifecycle.applicationDidLaunch()
                    await lifecycleManager.handleAppLaunch()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        Task {
                            await rootState.observability.lifecycle.sceneDidBecomeActive()
                            await lifecycleManager.handleDidBecomeActive()
                        }
                    case .background:
                        Task {
                            await rootState.observability.lifecycle.sceneDidEnterBackground()
                            await lifecycleManager.handleDidEnterBackground()
                        }
                    default:
                        break
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                    // Release any non-essential in-memory caches when the system is
                    // under memory pressure.  Add feature-level cache clears here
                    // as the app gains more caching infrastructure.
                    URLCache.shared.removeAllCachedResponses()
                }
        }
    }
}
