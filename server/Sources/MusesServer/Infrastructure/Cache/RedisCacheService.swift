import Foundation

struct RedisCacheService: CachePort {
    let endpoint: RedisRuntimeEndpoint
    let client: RedisRuntimeClient
    let keyPrefix: String

    init(endpoint: RedisRuntimeEndpoint, client: RedisRuntimeClient = .shared, keyPrefix: String = "muses_cache") {
        self.endpoint = endpoint
        self.client = client
        self.keyPrefix = keyPrefix
    }

    func get(_ key: String) async throws -> String? {
        let command = ["GET", prefixed(key)]
        let (response, _) = try await client.commandWithFallback(command, endpoints: [endpoint])
        switch response {
        case .bulkString(let value):
            return value
        default:
            return nil
        }
    }

    func set(_ key: String, value: String, ttl: TimeInterval) async throws {
        try await client.setEx(key: prefixed(key), value: value, seconds: max(1, Int(ttl.rounded())), endpoint: endpoint)
    }

    func delete(_ key: String) async throws {
        _ = try await client.del(key: prefixed(key), endpoint: endpoint)
    }

    func exists(_ key: String) async throws -> Bool {
        let command = ["EXISTS", prefixed(key)]
        let (response, _) = try await client.commandWithFallback(command, endpoints: [endpoint])
        switch response {
        case .integer(let count):
            return count > 0
        default:
            return false
        }
    }

    private func prefixed(_ key: String) -> String {
        "\(keyPrefix):\(key)"
    }
}
