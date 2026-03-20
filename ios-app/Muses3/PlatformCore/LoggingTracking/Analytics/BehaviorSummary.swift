import Foundation

public struct BehaviorSummary: Codable, Sendable {
    public let funnel: String
    public let step: String
    public let outcome: String

    public init(funnel: String, step: String, outcome: String) {
        self.funnel = funnel
        self.step = step
        self.outcome = outcome
    }
}
