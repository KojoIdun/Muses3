import Foundation

protocol CachePort: Sendable {
    func get(_ key: String) async throws -> String?
    func set(_ key: String, value: String, ttl: TimeInterval) async throws
    func delete(_ key: String) async throws
    func exists(_ key: String) async throws -> Bool
}

struct CacheKey {
    static func userProfile(_ userID: UUID) -> String { "profile:v1:\(userID.uuidString)" }
    static func feedTimeline(_ userID: UUID) -> String { "feed:v1:\(userID.uuidString)" }
    static func searchResults(_ query: String) -> String { "search:v1:\(query.lowercased().replacingOccurrences(of: " ", with: "_"))" }
    static func groupMembership(_ groupID: UUID) -> String { "group_membership:v1:\(groupID.uuidString)" }

    struct TTL {
        static let userProfile: TimeInterval = 3_600      // 1 hour
        static let feedTimeline: TimeInterval = 300        // 5 minutes
        static let searchResults: TimeInterval = 600       // 10 minutes
        static let groupMembership: TimeInterval = 1_800   // 30 minutes
    }
}
