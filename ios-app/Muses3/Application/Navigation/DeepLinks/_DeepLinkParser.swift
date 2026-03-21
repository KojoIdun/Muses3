import Foundation

public struct DeepLinkParser {
    private let telemetry: InfrastructureTelemetry

    public init(telemetry: InfrastructureTelemetry) {
        self.telemetry = telemetry
    }

    @discardableResult
    public func resolve(url: URL) async -> AppRoute? {
        let route: AppRoute?
        switch url.host?.lowercased() {
        case "login":
            route = .login
        default:
            route = nil
        }
        await telemetry.track(
            ObservabilityCatalog.Navigation.deepLinkResolution,
            featureArea: .platformCore,
            severity: route == nil ? .warning : .info,
            metadata: ["url": url.absoluteString, "resolved_route": route.map(String.init(describing:)) ?? "unresolved"],
            outcome: route == nil ? "failed" : "resolved"
        )
        return route
    }
}
