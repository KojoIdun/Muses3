import Foundation

public struct PerformanceTelemetry: Codable, Sendable {
    public let metricName: String
    public let durationMilliseconds: Double
    public let measurements: [String: Double]

    public init(metricName: String, durationMilliseconds: Double, measurements: [String: Double] = [:]) {
        self.metricName = metricName
        self.durationMilliseconds = durationMilliseconds
        self.measurements = measurements
    }
}
