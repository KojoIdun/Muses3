import Foundation

public nonisolated enum NetworkEnvironment: Sendable {
    private static let defaultDevelopmentBaseURL = URL(string: "http://10.0.0.219:8080")!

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
