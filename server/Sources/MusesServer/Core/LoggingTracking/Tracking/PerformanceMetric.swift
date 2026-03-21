import Foundation
import Vapor

struct PerformanceMetric: Content {
    let name: String
    let durationMs: Double
    let payload: [String: String]
}
