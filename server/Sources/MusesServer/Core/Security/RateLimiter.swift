import Foundation
import Vapor

struct RateLimitDecision: Sendable, Equatable {
    let allowed: Bool
    let remaining: Int
    let resetAt: Date
}

protocol GlobalRateLimitEvaluating: Sendable {
    func evaluate(key: String, limit: Int, windowSeconds: Int, now: Date) async -> RateLimitDecision
    func cleanup(olderThan cutoff: Date, windowSeconds: Int) async
}

actor InMemoryRateLimitStore: GlobalRateLimitEvaluating {
    struct Entry {
        var count: Int
        var windowStart: Date
    }

    private var entries: [String: Entry] = [:]

    func evaluate(key: String, limit: Int, windowSeconds: Int, now: Date) -> RateLimitDecision {
        let window = TimeInterval(max(1, windowSeconds))
        let effectiveLimit = max(1, limit)

        if var existing = entries[key] {
            if now.timeIntervalSince(existing.windowStart) >= window {
                existing = Entry(count: 0, windowStart: now)
            }

            if existing.count >= effectiveLimit {
                let resetAt = existing.windowStart.addingTimeInterval(window)
                entries[key] = existing
                return RateLimitDecision(allowed: false, remaining: 0, resetAt: resetAt)
            }

            existing.count += 1
            entries[key] = existing
            let remaining = max(0, effectiveLimit - existing.count)
            let resetAt = existing.windowStart.addingTimeInterval(window)
            return RateLimitDecision(allowed: true, remaining: remaining, resetAt: resetAt)
        }

        entries[key] = Entry(count: 1, windowStart: now)
        return RateLimitDecision(
            allowed: true,
            remaining: max(0, effectiveLimit - 1),
            resetAt: now.addingTimeInterval(window)
        )
    }

    func cleanup(olderThan cutoff: Date, windowSeconds: Int) {
        let window = TimeInterval(max(1, windowSeconds))
        entries = entries.filter { _, value in
            let expiresAt = value.windowStart.addingTimeInterval(window)
            return expiresAt >= cutoff
        }
    }
}

enum GlobalRateLimitBackend: Equatable {
    case inMemory
    case redis
}

struct GlobalRateLimitRedisConfiguration: Equatable {
    let url: String
    let keyPrefix: String

    static let defaultKeyPrefix = "muses:global:ratelimit"

    static func fromEnvironment(
        redisURL: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_URL"),
        keyPrefix: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX")
    ) -> GlobalRateLimitRedisConfiguration? {
        guard let rawURL = redisURL?.trimmingCharacters(in: .whitespacesAndNewlines), rawURL.isEmpty == false else {
            return nil
        }

        let normalizedPrefix = keyPrefix?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? defaultKeyPrefix

        return GlobalRateLimitRedisConfiguration(url: rawURL, keyPrefix: normalizedPrefix)
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}

actor RedisDeferredGlobalRateLimitStore: GlobalRateLimitEvaluating {
    private let fallback: InMemoryRateLimitStore
    private let keyPrefix: String

    init(
        keyPrefix: String = GlobalRateLimitRedisConfiguration.defaultKeyPrefix,
        fallback: InMemoryRateLimitStore = InMemoryRateLimitStore()
    ) {
        self.keyPrefix = RateLimitRedisKeyScoping.normalizedPrefix(keyPrefix)
        self.fallback = fallback
    }

    func evaluate(key: String, limit: Int, windowSeconds: Int, now: Date) async -> RateLimitDecision {
        let scoped = RateLimitRedisKeyScoping.scopedKey(prefix: keyPrefix, rawKey: key)
        return await fallback.evaluate(key: scoped, limit: limit, windowSeconds: windowSeconds, now: now)
    }

    func cleanup(olderThan cutoff: Date, windowSeconds: Int) async {
        await fallback.cleanup(olderThan: cutoff, windowSeconds: windowSeconds)
    }
}

enum GlobalRateLimiterStoreSelector {
    static func configuredBackend(_ raw: String?) -> GlobalRateLimitBackend {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              normalized.isEmpty == false
        else {
            return .inMemory
        }

        switch normalized {
        case "in_memory", "inmemory", "memory":
            return .inMemory
        case "redis":
            return .redis
        default:
            return .inMemory
        }
    }

    static func configuredBackend() -> GlobalRateLimitBackend {
        configuredBackend(Environment.get("GLOBAL_RATE_LIMIT_BACKEND"))
    }

    static func makeStore(logger: Logger) -> any GlobalRateLimitEvaluating {
        switch configuredBackend() {
        case .inMemory:
            return InMemoryRateLimitStore()
        case .redis:
            return makeRedisRequestedStore(logger: logger)
        }
    }

    private static func makeRedisRequestedStore(logger: Logger) -> any GlobalRateLimitEvaluating {
        guard let config = GlobalRateLimitRedisConfiguration.fromEnvironment() else {
            logger.warning(
                "GLOBAL_RATE_LIMIT_BACKEND=redis requested without GLOBAL_RATE_LIMIT_REDIS_URL; falling back to in-memory store",
                metadata: [
                    "global_rate_limit_backend": .string("redis"),
                    "global_rate_limit_backend_effective": .string("in_memory"),
                    "global_rate_limit_backend_reason": .string("missing_redis_url")
                ]
            )
            return InMemoryRateLimitStore()
        }

        logger.warning(
            "Global Redis limiter backend requested; adapter is deferred and currently mirrors in-memory behavior",
            metadata: [
                "global_rate_limit_backend": .string("redis"),
                "global_rate_limit_backend_effective": .string("redis_deferred"),
                "global_rate_limit_redis_url": .string(config.url),
                "global_rate_limit_redis_key_prefix": .string(config.keyPrefix)
            ]
        )
        return RedisDeferredGlobalRateLimitStore(keyPrefix: config.keyPrefix)
    }
}

enum GlobalRateLimiter {
    private static let store: any GlobalRateLimitEvaluating =
        GlobalRateLimiterStoreSelector.makeStore(logger: Logger(label: "global.rate_limit.backend"))

    static func evaluate(
        key: String,
        req: Request,
        defaultLimit: Int = 120,
        defaultWindowSeconds: Int = 60
    ) async -> RateLimitDecision {
        let limit = max(1, Environment.get("GLOBAL_RATE_LIMIT_PER_WINDOW").flatMap(Int.init) ?? defaultLimit)
        let window = max(1, Environment.get("GLOBAL_RATE_LIMIT_WINDOW_SECONDS").flatMap(Int.init) ?? defaultWindowSeconds)
        let now = Date()

        if Int.random(in: 0..<1000) == 1 {
            await store.cleanup(olderThan: now, windowSeconds: window)
        }

        return await store.evaluate(key: key, limit: limit, windowSeconds: window, now: now)
    }

    static func rateLimitHeaders(for decision: RateLimitDecision) -> HTTPHeaders {
        var headers = HTTPHeaders()
        headers.replaceOrAdd(name: "X-RateLimit-Remaining", value: String(decision.remaining))
        headers.replaceOrAdd(name: "X-RateLimit-Reset", value: String(Int(decision.resetAt.timeIntervalSince1970)))
        return headers
    }
}
