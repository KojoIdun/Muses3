import Foundation

public struct ClientCapabilities: Sendable {
    public let supportsDebugOverlay: Bool
    public let supportsLocalTelemetryRetention: Bool
    public let supportsBackgroundFlush: Bool

    public init(
        supportsDebugOverlay: Bool = BuildEnvironment.current.isDebug,
        supportsLocalTelemetryRetention: Bool = true,
        supportsBackgroundFlush: Bool = true
    ) {
        self.supportsDebugOverlay = supportsDebugOverlay
        self.supportsLocalTelemetryRetention = supportsLocalTelemetryRetention
        self.supportsBackgroundFlush = supportsBackgroundFlush
    }
}
