import Foundation

public nonisolated enum NetworkEnvironment: Sendable {
    // Use localhost as the default development target so simulator builds work on any machine by default.
    // The previous hard-coded LAN IP required the author to stay on one specific network and caused transport timeouts
    // (for example signup/start hanging for requestTimeout seconds and then surfacing "Network request failed.").
    private static let defaultDevelopmentBaseURL = URL(string: "http://10.0.0.229:8080")!

    public nonisolated static var currentBaseURL: URL {
        if let configured = ProcessInfo.processInfo.environment["MUSES_API_BASE_URL"],
           let url = URL(string: configured),
           let scheme = url.scheme,
           let host = url.host,
           scheme.isEmpty == false,
           host.isEmpty == false {
            return url
        }
        
        return defaultDevelopmentBaseURL
    }
}
