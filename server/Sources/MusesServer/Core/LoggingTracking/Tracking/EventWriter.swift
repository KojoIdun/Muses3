protocol EventWriter: Sendable {
    func write(_ event: AnalyticsEvent) async throws
}
