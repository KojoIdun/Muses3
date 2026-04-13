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
    struct ThrottleCooldownConfiguration: Sendable, Equatable {
        let threshold: Int
        let cooldownSeconds: TimeInterval

        static let disabled = ThrottleCooldownConfiguration(
            threshold: 0,
            cooldownSeconds: 0
        )

        var isEnabled: Bool {
            threshold > 0 && cooldownSeconds > 0
        }
    }

    struct ThrottleState: Sendable, Equatable {
        var streak: Int
        var cooldownUntil: Date?
    }

    struct Entry {
        var timestamps: [Date]
        var lastSeen: Date
        var throttleState: ThrottleState
    }

    private let maxTrackedKeys: Int
    private let maxTimestampsPerKey: Int
    private let throttleCooldown: ThrottleCooldownConfiguration

    private var hits: [String: Entry] = [:] // Per-key rolling timestamp history used to enforce request limits.

    init(
        maxTrackedKeys: Int = 50_000,
        maxTimestampsPerKey: Int = 256,
        throttleCooldown: ThrottleCooldownConfiguration = .disabled
    ) {
        self.maxTrackedKeys = max(100, maxTrackedKeys)
        self.maxTimestampsPerKey = max(8, maxTimestampsPerKey)
        self.throttleCooldown = throttleCooldown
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
        var entry = hits[key] ?? Entry(
            timestamps: [],
            lastSeen: now,
            throttleState: ThrottleState(streak: 0, cooldownUntil: nil)
        )
        var timestamps = entry.timestamps // Load existing timestamps for this key or start empty if none exist.
        timestamps = pruneExpiredTimestamps(timestamps, cutoff: cutoff) // Remove expired timestamps to keep memory bounded.

        if let blockedDecision = cooldownDecisionIfBlocked(
            entry: entry,
            now: now,
            fallbackWindowSeconds: effectiveWindow
        ) {
            entry.timestamps = clampTimestampsToCapacity(timestamps)
            entry.lastSeen = now
            hits[key] = entry
            pruneKeysIfNeeded()
            return blockedDecision
        }

        let windowStart = timestamps.first ?? now
        let resetAt = windowStart.addingTimeInterval(effectiveWindow)

        if timestamps.count >= effectiveLimit { // If we already have too many hits in the window, deny the request.
            entry.timestamps = clampTimestampsToCapacity(timestamps)
            entry.lastSeen = now
            entry.throttleState = applyThrottle(
                state: entry.throttleState,
                now: now
            )
            hits[key] = entry // Save the cleaned list so future checks stay accurate.
            pruneKeysIfNeeded()
            return AuthRateLimitDecision(
                allowed: false,
                remaining: 0,
                resetAt: effectiveResetAt(
                    baseResetAt: resetAt,
                    cooldownUntil: entry.throttleState.cooldownUntil
                )
            )
        }

        timestamps.append(now) // Record this request time so subsequent requests count it.
        entry.timestamps = clampTimestampsToCapacity(timestamps)
        entry.lastSeen = now
        entry.throttleState = resetThrottleStateOnAllowed(entry.throttleState)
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
            let retainedThrottle = normalizedThrottleState(
                value.throttleState,
                now: cutoff
            )
            guard retained.isEmpty == false || retainedThrottle.cooldownUntil != nil else {
                continue
            }

            cleaned[key] = Entry(
                timestamps: clampTimestampsToCapacity(retained),
                lastSeen: value.lastSeen,
                throttleState: retainedThrottle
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

    private func applyThrottle(
        state: ThrottleState,
        now: Date
    ) -> ThrottleState {
        guard throttleCooldown.isEnabled else {
            return ThrottleState(streak: 0, cooldownUntil: nil)
        }

        let normalized = normalizedThrottleState(state, now: now)
        let nextStreak = normalized.streak + 1
        guard nextStreak >= throttleCooldown.threshold else {
            return ThrottleState(
                streak: nextStreak,
                cooldownUntil: normalized.cooldownUntil
            )
        }

        return ThrottleState(
            streak: 0,
            cooldownUntil: now.addingTimeInterval(throttleCooldown.cooldownSeconds)
        )
    }

    private func resetThrottleStateOnAllowed(_ state: ThrottleState) -> ThrottleState {
        guard throttleCooldown.isEnabled else {
            return ThrottleState(streak: 0, cooldownUntil: nil)
        }

        if state.cooldownUntil == nil, state.streak == 0 {
            return state
        }

        return ThrottleState(streak: 0, cooldownUntil: nil)
    }

    private func normalizedThrottleState(
        _ state: ThrottleState,
        now: Date
    ) -> ThrottleState {
        guard throttleCooldown.isEnabled else {
            return ThrottleState(streak: 0, cooldownUntil: nil)
        }

        guard let cooldownUntil = state.cooldownUntil else {
            return state
        }

        if cooldownUntil > now {
            return state
        }

        return ThrottleState(streak: 0, cooldownUntil: nil)
    }

    private func cooldownDecisionIfBlocked(
        entry: Entry,
        now: Date,
        fallbackWindowSeconds: TimeInterval
    ) -> AuthRateLimitDecision? {
        let normalized = normalizedThrottleState(entry.throttleState, now: now)
        guard let cooldownUntil = normalized.cooldownUntil else {
            return nil
        }

        guard cooldownUntil > now else {
            return nil
        }

        let fallbackResetAt = now.addingTimeInterval(max(1, fallbackWindowSeconds))
        return AuthRateLimitDecision(
            allowed: false,
            remaining: 0,
            resetAt: effectiveResetAt(
                baseResetAt: fallbackResetAt,
                cooldownUntil: cooldownUntil
            )
        )
    }

    private func effectiveResetAt(
        baseResetAt: Date,
        cooldownUntil: Date?
    ) -> Date {
        guard let cooldownUntil else {
            return baseResetAt
        }
        return max(baseResetAt, cooldownUntil)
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

actor RedisAuthRateLimitStore: AuthRateLimitEvaluating {
    private let runtimeClient: RedisRuntimeClient
    private let endpoint: RedisRuntimeEndpoint?
    private let keyPrefix: String
    private let fallback: AuthRateLimitStore
    private let throttleCooldown: AuthRateLimitStore.ThrottleCooldownConfiguration

    init(
        redisURL: String,
        keyPrefix: String = AuthRateLimitRedisConfiguration.defaultKeyPrefix,
        fallback: AuthRateLimitStore = AuthRateLimitStore(),
        runtimeClient: RedisRuntimeClient = .shared,
        throttleCooldown: AuthRateLimitStore.ThrottleCooldownConfiguration = .disabled
    ) {
        self.keyPrefix = RateLimitRedisKeyScoping.normalizedPrefix(keyPrefix)
        self.fallback = fallback
        self.runtimeClient = runtimeClient
        self.endpoint = try? RedisRuntimeEndpoint.parse(url: redisURL)
        self.throttleCooldown = throttleCooldown
    }

    func evaluate(
        key: String,
        maxRequests: Int,
        windowSeconds: TimeInterval,
        now: Date
    ) async -> AuthRateLimitDecision {
        let scopedKey = RateLimitRedisKeyScoping.scopedKey(prefix: keyPrefix, rawKey: key)
        guard let endpoint else {
            return await fallback.evaluate(
                key: scopedKey,
                maxRequests: maxRequests,
                windowSeconds: windowSeconds,
                now: now
            )
        }
        let limit = max(1, maxRequests)
        let window = max(1, Int(windowSeconds.rounded(.up)))
        let cooldownEnabled = throttleCooldown.isEnabled
        let cooldownKey = "\(scopedKey):cooldown"
        let streakKey = "\(scopedKey):streak"

        do {
            var cooldownTTL = 0
            if cooldownEnabled {
                cooldownTTL = try await runtimeClient.ttl(key: cooldownKey, endpoint: endpoint)
                if cooldownTTL > 0 {
                    return AuthRateLimitDecision(
                        allowed: false,
                        remaining: 0,
                        resetAt: now.addingTimeInterval(TimeInterval(cooldownTTL))
                    )
                }
            }

            let count = try await runtimeClient.incr(key: scopedKey, endpoint: endpoint)
            if count == 1 {
                _ = try await runtimeClient.expire(key: scopedKey, seconds: window, endpoint: endpoint)
            }
            let windowTTL = max(1, try await safeWindowTTL(key: scopedKey, fallbackWindow: window))

            if count > limit {
                if cooldownEnabled {
                    let streak = try await runtimeClient.incr(key: streakKey, endpoint: endpoint)
                    if streak == 1 {
                        _ = try await runtimeClient.expire(key: streakKey, seconds: window, endpoint: endpoint)
                    }
                    if streak >= throttleCooldown.threshold {
                        try await runtimeClient.setEx(
                            key: cooldownKey,
                            value: "1",
                            seconds: Int(throttleCooldown.cooldownSeconds.rounded(.up)),
                            endpoint: endpoint
                        )
                        _ = try await runtimeClient.del(key: streakKey, endpoint: endpoint)
                        cooldownTTL = Int(throttleCooldown.cooldownSeconds.rounded(.up))
                    }
                }

                let resetInterval = max(windowTTL, cooldownTTL)
                return AuthRateLimitDecision(
                    allowed: false,
                    remaining: 0,
                    resetAt: now.addingTimeInterval(TimeInterval(resetInterval))
                )
            }

            if cooldownEnabled {
                _ = try await runtimeClient.del(key: streakKey, endpoint: endpoint)
            }
            let remaining = max(0, limit - count)
            return AuthRateLimitDecision(
                allowed: true,
                remaining: remaining,
                resetAt: now.addingTimeInterval(TimeInterval(windowTTL))
            )
        } catch {
            return await fallback.evaluate(
                key: scopedKey,
                maxRequests: limit,
                windowSeconds: TimeInterval(window),
                now: now
            )
        }
    }

    func cleanup(
        olderThan cutoff: Date,
        windowSeconds: TimeInterval
    ) async {
        await fallback.cleanup(olderThan: cutoff, windowSeconds: windowSeconds)
    }

    private func safeWindowTTL(
        key: String,
        fallbackWindow: Int
    ) async throws -> Int {
        let ttl = try await runtimeClient.ttl(key: key, endpoint: endpoint)
        if ttl > 0 {
            return ttl
        }
        _ = try await runtimeClient.expire(key: key, seconds: fallbackWindow, endpoint: endpoint)
        return fallbackWindow
    }
}
