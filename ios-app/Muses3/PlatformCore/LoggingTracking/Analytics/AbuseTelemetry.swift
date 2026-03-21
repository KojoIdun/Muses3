import Foundation

public struct AbuseTelemetry: Codable, Sendable {
    public let signal: String
    public let action: String

    public init(signal: String, action: String) {
        self.signal = signal
        self.action = action
    }
}
