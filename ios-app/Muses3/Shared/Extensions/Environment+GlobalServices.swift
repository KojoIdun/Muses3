import SwiftUI

private struct SessionManagerKey: EnvironmentKey {
    static let defaultValue: any SessionManaging = SessionManager(
        tokenStore: AuthTokenStore(),
        initialSession: nil
    )
}

private struct AppRouterKey: EnvironmentKey {
    static let defaultValue: any Routing = AppRouter()
}

private struct DependencyContainerKey: EnvironmentKey {
    static let defaultValue = DependencyContainer()
}

private struct ObservabilityKey: EnvironmentKey {
    static let defaultValue = DependencyContainer().observability
}

public extension EnvironmentValues {
    var sessionManager: any SessionManaging {
        get { self[SessionManagerKey.self] }
        set { self[SessionManagerKey.self] = newValue }
    }

    var appRouter: any Routing {
        get { self[AppRouterKey.self] }
        set { self[AppRouterKey.self] = newValue }
    }

    var dependencyContainer: DependencyContainer {
        get { self[DependencyContainerKey.self] }
        set { self[DependencyContainerKey.self] = newValue }
    }

    var observability: ObservabilityCenter {
        get { self[ObservabilityKey.self] }
        set { self[ObservabilityKey.self] = newValue }
    }
}
