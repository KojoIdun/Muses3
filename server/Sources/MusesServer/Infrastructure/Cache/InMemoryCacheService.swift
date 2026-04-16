import Foundation

actor InMemoryCacheService: CachePort {
    private struct Entry {
        let value: String
        let expiresAt: Date
        var isExpired: Bool { Date() > expiresAt }
    }

    private var store: [String: Entry] = [:]

    func get(_ key: String) async throws -> String? {
        guard let entry = store[key], !entry.isExpired else {
            store[key] = nil
            return nil
        }
        return entry.value
    }

    func set(_ key: String, value: String, ttl: TimeInterval) async throws {
        store[key] = Entry(value: value, expiresAt: Date().addingTimeInterval(ttl))
    }

    func delete(_ key: String) async throws {
        store[key] = nil
    }

    func exists(_ key: String) async throws -> Bool {
        guard let entry = store[key], !entry.isExpired else {
            store[key] = nil
            return false
        }
        return true
    }

    func purgeExpired() {
        store = store.filter { !$0.value.isExpired }
    }
}
