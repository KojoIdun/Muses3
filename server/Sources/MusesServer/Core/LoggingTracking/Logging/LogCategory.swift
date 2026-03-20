import Foundation

enum LogCategory: String, Codable {
    case request, telemetry, audit, security, worker, persistence, error
}
