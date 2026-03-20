import Foundation

public struct AnalyticsPayload: Codable, Sendable, Hashable {
    public let attributes: [String: String]

    public init(attributes: [String: String] = [:]) {
        self.attributes = attributes
    }
}
