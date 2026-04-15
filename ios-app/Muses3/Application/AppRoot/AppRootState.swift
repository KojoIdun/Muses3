//
//  AppRootState.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
//  This file defines the global runtime state container for the entire application.
//
//  Responsibilities:
//  - Own the long-lived global services required at app root.
//  - Retain session state for the app lifetime.
//  - Retain navigation state for the app lifetime.
//  - Retain the coordinator that binds auth state to navigation.
//  - Expose only the services SwiftUI root views need to render and route.
//

import Foundation // Needed for base language/runtime types and to keep the file aligned with the rest of the app shell.
import Combine // Needed because this type is an ObservableObject that participates in SwiftUI/Combine-driven app state.

@MainActor // Root application state must live on the main actor because it owns UI-observed services and routing state.
public final class AppRootState: ObservableObject { // Final prevents subclass-specific app root behavior that could fragment global state ownership.
    
    // MARK: - Global Services
    
    /// Runtime authentication/session boundary for the whole app.
    ///
    /// Stored as the protocol type so:
    /// - features do not depend on a concrete session manager,
    /// - tests can inject substitutes,
    /// - app root stays aligned with clean architecture boundaries.
    public let sessionManager: any SessionManaging
    
    /// Concrete router exposed to SwiftUI.
    ///
    /// This remains concrete instead of protocol-typed because:
    /// - SwiftUI bindings need direct access to the ObservableObject router,
    /// - AppRootView will bind into its published root/path state,
    /// - router lifetime must match the app lifetime.
    public let router: AppRouter

    /// Shared auth token store retained for the entire app lifetime.
    ///
    /// Keeping one instance avoids recreating keychain-wrapper dependencies during route rendering.
    public let authTokenStore: AuthTokenStore
    public let observability: ObservabilityCenter
    public let infrastructureTelemetry: InfrastructureTelemetry

    /// Shared auth API client retained for the entire app lifetime.
    ///
    /// This keeps transport dependencies stable and avoids per-route client reconstruction.
    let authAPIClient: any APIClient

    /// Silently rotates the access token before it expires and on reactive 401 recovery.
    let tokenRefreshService: TokenRefreshService

    /// Requests push notification permission and uploads the device token to the server.
    let pushNotificationService: PushNotificationService

    /// Publishes network connectivity state so features can adapt to going offline.
    let networkReachabilityService: NetworkReachabilityService

    /// Retained signup module graph so signup flow objects are not rebuilt on every root view redraw.
    let signupModule: SignupAssembly.Module
    
    
    // MARK: - Coordinator
    
    /// Retained coordinator that bridges session changes into root navigation decisions.
    ///
    /// This is intentionally private because:
    /// - views should not talk to the coordinator directly,
    /// - only app root should own this bridge object,
    /// - retaining it here ensures its Combine subscriptions stay alive for the full app lifetime.
    private let coordinator: AppCoordinator
    
    
    // MARK: - Init
    
    /// Creates the global root-state container for the application.
    ///
    /// - Parameters:
    ///   - sessionManager: Long-lived runtime session service.
    ///   - router: Long-lived root/navigation router.
    public init(
        sessionManager: any SessionManaging,
        router: AppRouter,
        authTokenStore: AuthTokenStore,
        observability: ObservabilityCenter
    ) {
        self.sessionManager = sessionManager // Store the injected session boundary because the entire app depends on one shared auth truth source.
        self.router = router // Store the injected router because root view rendering and navigation binding depend on one shared router instance.

        self.observability = observability
        let infrastructureTelemetry = InfrastructureTelemetry(analytics: observability.analytics, diagnostics: observability.diagnostics)
        self.infrastructureTelemetry = infrastructureTelemetry
        self.authTokenStore = authTokenStore // Retain shared token store for app lifetime reuse.

        // Build TokenRefreshService before VaporAPIClient so it can be captured
        // in the 401 recovery closure without a circular dependency.
        let tokenRefreshService = TokenRefreshService(
            tokenStore: authTokenStore,
            sessionManager: sessionManager
        )
        self.tokenRefreshService = tokenRefreshService

        let sharedAuthAPIClient = VaporAPIClient(
            tokenStore: authTokenStore,
            telemetry: infrastructureTelemetry,
            onAuthorizationFailure: { [weak tokenRefreshService, weak sessionManager] reason in
                // Attempt a silent token refresh before forcing a logout.
                // If the refresh succeeds the next request will use the new token;
                // if it fails the session is cleared and navigation resets to landing.
                let refreshed = await tokenRefreshService?.attemptRefresh() ?? false
                if !refreshed {
                    await MainActor.run {
                        sessionManager?.forceSignOutAfterAuthFailure(reason: reason)
                    }
                }
            }
        ) // Build one shared auth API client so root routing can reuse transport dependencies safely.
        self.authAPIClient = sharedAuthAPIClient

        self.pushNotificationService = PushNotificationService(apiClient: sharedAuthAPIClient)
        self.networkReachabilityService = NetworkReachabilityService()

        self.signupModule = SignupAssembly.makeModule( // Build and retain the signup module once so presenter/flow state survive root redraws.
            router: router,
            apiClient: sharedAuthAPIClient,
            sessionManager: sessionManager,
            telemetry: infrastructureTelemetry
        )
        
        self.coordinator = AppCoordinator(
            sessionManager: sessionManager, // Pass the same shared session boundary so coordinator routing reflects the exact app-wide auth state.
            router: router, // Pass the same shared router so coordinator route changes mutate the exact navigation object SwiftUI is observing.
            telemetry: infrastructureTelemetry
        ) // Retain the coordinator immediately so auth-to-navigation observation begins and stays alive for app lifetime.
    }
}
