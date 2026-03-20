import Foundation

public enum AnalyticsEventType: String, Codable, CaseIterable, Sendable {
    case screenView = "screen_view"
    case userAction = "user_action"
    case conversion
    case performance
    case abuseSignal = "abuse_signal"
    case invariant
}
