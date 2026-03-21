import Foundation

public nonisolated struct AnalyticsSamplingPolicy: Sendable {
    public let defaultRate: Double
    public let criticalEvents: Set<String>

    public init(defaultRate: Double = 1.0, criticalEvents: Set<String> = []) {
        self.defaultRate = min(max(defaultRate, 0), 1)
        self.criticalEvents = criticalEvents
    }

    public func shouldSample(event: AnalyticsEvent) -> Bool {
        if criticalEvents.contains(event.name) || event.context.privacyClassification == .publicTelemetry {
            return true
        }

        guard defaultRate < 1 else { return true }
        guard defaultRate > 0 else { return false }

        let bucket = abs(event.id.uuidString.hashValue % 10_000)
        return Double(bucket) / 10_000.0 < defaultRate
    }
}
