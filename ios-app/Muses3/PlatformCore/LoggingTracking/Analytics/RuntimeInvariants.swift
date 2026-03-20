import Combine
import Foundation

public struct RuntimeInvariantViolation: Codable, Sendable {
    public let name: String
    public let details: [String: String]

    public init(name: String, details: [String: String] = [:]) {
        self.name = name
        self.details = details
    }
}
