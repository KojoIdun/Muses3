import Foundation

public actor RealtimeTelemetryClient {
    private let telemetry: InfrastructureTelemetry
    private let featureArea: FeatureArea
    private var reconnectAttempts = 0

    public init(telemetry: InfrastructureTelemetry, featureArea: FeatureArea = .messaging) {
        self.telemetry = telemetry
        self.featureArea = featureArea
    }

    public func connectStarted(endpoint: String) async {
        await telemetry.track(ObservabilityCatalog.Realtime.connectStarted, featureArea: featureArea, metadata: ["endpoint": endpoint])
    }

    public func connected(endpoint: String) async {
        reconnectAttempts = 0
        await telemetry.track(ObservabilityCatalog.Realtime.connected, featureArea: featureArea, metadata: ["endpoint": endpoint], outcome: "connected")
    }

    public func disconnected(endpoint: String, reason: String) async {
        await telemetry.track(ObservabilityCatalog.Realtime.disconnected, featureArea: featureArea, severity: .warning, metadata: ["endpoint": endpoint, "reason": reason], outcome: "disconnected")
    }

    public func reconnectScheduled(endpoint: String, delay: TimeInterval) async {
        reconnectAttempts += 1
        await telemetry.track(ObservabilityCatalog.Realtime.reconnectScheduled, featureArea: featureArea, severity: .notice, metadata: ["endpoint": endpoint, "delay_seconds": String(format: "%.2f", delay), "attempt": String(reconnectAttempts)], outcome: "scheduled")
    }

    public func reconnectExhausted(endpoint: String) async {
        let correlation = CorrelationContext.requestScoped()
        let appError = AppError(code: .realtimeConnectionFailed, category: .network, severity: .error, retryPolicy: .never, userVisibility: .banner, retryable: false, correlation: correlation, message: "Realtime reconnect exhausted", metadata: ["endpoint": endpoint, "attempts": String(reconnectAttempts)])
        await telemetry.track(ObservabilityCatalog.Realtime.reconnectExhausted, featureArea: featureArea, severity: .error, correlation: correlation, metadata: appError.metadata, outcome: "exhausted")
    }
}
