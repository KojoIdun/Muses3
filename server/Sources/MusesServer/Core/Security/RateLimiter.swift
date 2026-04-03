import Foundation
import Vapor

struct RateLimitDecision: Sendable {
    let allowed: Bool
    let remaining: Int
    let resetAt: Date
}

actor InMemoryRateLimitStore {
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

enum GlobalRateLimiter {
    private static let store = InMemoryRateLimitStore()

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
