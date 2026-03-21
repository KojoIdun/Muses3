import SwiftUI

private let defaultDependencyContainer = DependencyContainer()
private let defaultInfrastructureTelemetry = InfrastructureTelemetry(
    analytics: defaultDependencyContainer.observability.analytics,
    diagnostics: defaultDependencyContainer.observability.diagnostics
)

private struct SessionManagerKey: EnvironmentKey {
    static let defaultValue: any SessionManaging = SessionManager(
        tokenStore: AuthTokenStore(),
        initialSession: nil,
        telemetry: defaultInfrastructureTelemetry
    )
}

private struct AppRouterKey: EnvironmentKey {
    static let defaultValue: any Routing = AppRouter(telemetry: defaultInfrastructureTelemetry)
}

private struct DependencyContainerKey: EnvironmentKey {
    static let defaultValue = defaultDependencyContainer
}

private struct ObservabilityKey: EnvironmentKey {
    static let defaultValue = defaultDependencyContainer.observability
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
