import Foundation

public enum LogCategory: String, Codable, CaseIterable, Sendable {
    case application
    case analytics
    case diagnostics
    case networking
    case persistence
    case security
    case ui
    case error
}
