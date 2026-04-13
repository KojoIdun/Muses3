import Foundation // Needed for Date and TimeInterval used to implement rolling windows safely.

struct AuthRateLimitDecision: Sendable, Equatable {
    let allowed: Bool
    let remaining: Int
    let resetAt: Date
}

protocol AuthRateLimitEvaluating: Sendable {
    func evaluate(
        key: String,
        maxRequests: Int,
        windowSeconds: TimeInterval,
        now: Date
    ) async -> AuthRateLimitDecision

    func cleanup(
        olderThan cutoff: Date,
        windowSeconds: TimeInterval
    ) async
}

extension AuthRateLimitEvaluating {
    func evaluate(
        key: String,
        maxRequests: Int,
        windowSeconds: TimeInterval
    ) async -> AuthRateLimitDecision {
        await evaluate(
            key: key,
            maxRequests: maxRequests,
            windowSeconds: windowSeconds,
            now: Date()
        )
    }

    func isAllowed(key: String, maxRequests: Int, windowSeconds: TimeInterval) async -> Bool {
        let decision = await evaluate(
            key: key,
            maxRequests: maxRequests,
            windowSeconds: windowSeconds,
            now: Date()
        )
        return decision.allowed
    }

    func cleanup(
        olderThan cutoff: Date,
        windowSeconds: TimeInterval
    ) async {}
}

/// Actor that stores rate-limit timestamps in a concurrency-safe way.
/// Swift 6 requires shared mutable state to be isolated; actors provide that isolation.
actor AuthRateLimitStore: AuthRateLimitEvaluating { // Actor guarantees only one task mutates the state at a time.
    struct Entry {
        var timestamps: [Date]
        var lastSeen: Date
    }

    private let maxTrackedKeys: Int
    private let maxTimestampsPerKey: Int

    private var hits: [String: Entry] = [:] // Per-key rolling timestamp history used to enforce request limits.

    init(
        maxTrackedKeys: Int = 50_000,
        maxTimestampsPerKey: Int = 256
    ) {
        self.maxTrackedKeys = max(100, maxTrackedKeys)
        self.maxTimestampsPerKey = max(8, maxTimestampsPerKey)
    }

    /// Returns a decision including remaining capacity and reset timestamp.
    func evaluate(
        key: String,
        maxRequests: Int,
        windowSeconds: TimeInterval,
        now: Date = Date()
    ) -> AuthRateLimitDecision {
        let effectiveWindow = max(1, windowSeconds)
        let effectiveLimit = max(1, maxRequests)
        let cutoff = now.addingTimeInterval(-effectiveWindow) // Requests older than this do not count toward the limit.
        var entry = hits[key] ?? Entry(timestamps: [], lastSeen: now)
        var timestamps = entry.timestamps // Load existing timestamps for this key or start empty if none exist.
        timestamps = pruneExpiredTimestamps(timestamps, cutoff: cutoff) // Remove expired timestamps to keep memory bounded.
        let windowStart = timestamps.first ?? now
        let resetAt = windowStart.addingTimeInterval(effectiveWindow)

        if timestamps.count >= effectiveLimit { // If we already have too many hits in the window, deny the request.
            entry.timestamps = clampTimestampsToCapacity(timestamps)
            entry.lastSeen = now
            hits[key] = entry // Save the cleaned list so future checks stay accurate.
            pruneKeysIfNeeded()
            return AuthRateLimitDecision(allowed: false, remaining: 0, resetAt: resetAt)
        }

        timestamps.append(now) // Record this request time so subsequent requests count it.
        entry.timestamps = clampTimestampsToCapacity(timestamps)
        entry.lastSeen = now
        hits[key] = entry // Persist updated history.
        pruneKeysIfNeeded()
        let remaining = max(0, effectiveLimit - timestamps.count)
        return AuthRateLimitDecision(allowed: true, remaining: remaining, resetAt: resetAt)
    }

    func cleanup(
        olderThan cutoff: Date,
        windowSeconds: TimeInterval
    ) {
        let effectiveWindow = max(1, windowSeconds)
        let expirationCutoff = cutoff.addingTimeInterval(-effectiveWindow)

        var cleaned: [String: Entry] = [:]
        cleaned.reserveCapacity(min(hits.count, maxTrackedKeys))

        for (key, value) in hits {
            let retained = pruneExpiredTimestamps(value.timestamps, cutoff: expirationCutoff)
            guard retained.isEmpty == false else {
                continue
            }

            cleaned[key] = Entry(
                timestamps: clampTimestampsToCapacity(retained),
                lastSeen: value.lastSeen
            )
        }

        hits = cleaned
    }

    private func pruneExpiredTimestamps(_ timestamps: [Date], cutoff: Date) -> [Date] {
        if timestamps.isEmpty {
            return []
        }

        var firstValidIndex: Int?
        for (index, timestamp) in timestamps.enumerated() {
            if timestamp >= cutoff {
                firstValidIndex = index
                break
            }
        }

        guard let index = firstValidIndex else {
            return []
        }

        return Array(timestamps[index...])
    }

    private func clampTimestampsToCapacity(_ timestamps: [Date]) -> [Date] {
        guard timestamps.count > maxTimestampsPerKey else {
            return timestamps
        }
        return Array(timestamps.suffix(maxTimestampsPerKey))
    }

    private func pruneKeysIfNeeded() {
        guard hits.count > maxTrackedKeys else {
            return
        }

        let overflow = hits.count - maxTrackedKeys
        let victims = hits
            .map { (key: $0.key, lastSeen: $0.value.lastSeen) }
            .sorted {
                if $0.lastSeen != $1.lastSeen {
                    return $0.lastSeen < $1.lastSeen
                }
                return $0.key < $1.key
            }
            .prefix(overflow)

        for victim in victims {
            hits.removeValue(forKey: victim.key)
        }

    }
}

/// Temporary shim backend used while Redis wiring lands.
///
/// This keeps backend-selection semantics and observability stable without changing
/// runtime limiter behavior in environments that have not rolled out Redis yet.
actor RedisDeferredAuthRateLimitStore: AuthRateLimitEvaluating {
    private let fallback: AuthRateLimitStore
    private let keyPrefix: String

    init(
        keyPrefix: String = AuthRateLimitRedisConfiguration.defaultKeyPrefix,
        fallback: AuthRateLimitStore = AuthRateLimitStore()
    ) {
        self.keyPrefix = RateLimitRedisKeyScoping.normalizedPrefix(keyPrefix)
        self.fallback = fallback
    }

    func evaluate(
        key: String,
        maxRequests: Int,
        windowSeconds: TimeInterval,
        now: Date
    ) async -> AuthRateLimitDecision {
        let scoped = RateLimitRedisKeyScoping.scopedKey(prefix: keyPrefix, rawKey: key)
        await fallback.evaluate(
            key: scoped,
            maxRequests: maxRequests,
            windowSeconds: windowSeconds,
            now: now
        )
    }

    func cleanup(
        olderThan cutoff: Date,
        windowSeconds: TimeInterval
    ) async {
        await fallback.cleanup(olderThan: cutoff, windowSeconds: windowSeconds)
    }
}
