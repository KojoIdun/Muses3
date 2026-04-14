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
        var count: Int
        var windowStart: Date
        var throttleState: ThrottleState
    }

    private let throttleCooldown: ThrottleCooldownConfiguration
    private var entries: [String: Entry] = [:]

    init(
        throttleCooldown: ThrottleCooldownConfiguration = .disabled
    ) {
        self.throttleCooldown = throttleCooldown
    }

    func evaluate(key: String, limit: Int, windowSeconds: Int, now: Date) -> RateLimitDecision {
        let window = TimeInterval(max(1, windowSeconds))
        let effectiveLimit = max(1, limit)
        var entry = entries[key] ?? Entry(
            count: 0,
            windowStart: now,
            throttleState: ThrottleState(streak: 0, cooldownUntil: nil)
        )

        entry.throttleState = normalizedThrottleState(entry.throttleState, now: now)
        if let cooldownUntil = entry.throttleState.cooldownUntil, cooldownUntil > now {
            entries[key] = entry
            return RateLimitDecision(
                allowed: false,
                remaining: 0,
                resetAt: max(now.addingTimeInterval(window), cooldownUntil)
            )
        }

        if now.timeIntervalSince(entry.windowStart) >= window {
            entry.count = 0
            entry.windowStart = now
        }

        if entry.count >= effectiveLimit {
            entry.throttleState = applyThrottle(state: entry.throttleState, now: now)
            entries[key] = entry
            let resetAt = entry.windowStart.addingTimeInterval(window)
            return RateLimitDecision(
                allowed: false,
                remaining: 0,
                resetAt: max(resetAt, entry.throttleState.cooldownUntil ?? resetAt)
            )
        }

        entry.count += 1
        entry.throttleState = resetThrottleStateOnAllowed(entry.throttleState)
        entries[key] = entry
        let remaining = max(0, effectiveLimit - entry.count)
        let resetAt = entry.windowStart.addingTimeInterval(window)
        return RateLimitDecision(allowed: true, remaining: remaining, resetAt: resetAt)
    }

    func cleanup(olderThan cutoff: Date, windowSeconds: Int) {
        let window = TimeInterval(max(1, windowSeconds))
        var cleaned: [String: Entry] = [:]
        cleaned.reserveCapacity(entries.count)

        for (key, value) in entries {
            let expiresAt = value.windowStart.addingTimeInterval(window)
            let cooldownState = normalizedThrottleState(value.throttleState, now: cutoff)
            let cooldownActive = cooldownState.cooldownUntil != nil
            guard expiresAt >= cutoff || cooldownActive else {
                continue
            }

            cleaned[key] = Entry(
                count: value.count,
                windowStart: value.windowStart,
                throttleState: cooldownState
            )
        }
        entries = cleaned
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
}

enum GlobalRateLimitBackend: Equatable {
    case inMemory
    case redis
}

struct GlobalRateLimitRedisConfiguration: Equatable {
    let url: String
    let keyPrefix: String
    let connectTimeoutSeconds: TimeInterval
    let readTimeoutSeconds: TimeInterval
    let writeTimeoutSeconds: TimeInterval
    let failureThreshold: Int
    let failureCooldownSeconds: TimeInterval
    let idleSocketTTLSeconds: TimeInterval
    let healthRetentionTTLSeconds: TimeInterval
    let maxTrackedEndpoints: Int
    let eventHistoryLimit: Int
    let healthMonitorEnabled: Bool
    let healthMonitorIntervalSeconds: TimeInterval
    let healthMonitorUnhealthyWarnThreshold: Int
    let healthMonitorStartupDelaySeconds: TimeInterval
    let healthMonitorIntervalJitterRatio: Double
    let healthMonitorTransitionHistoryLimit: Int
    let governanceTrackerEnabled: Bool
    let governanceDecisionHistoryLimit: Int
    let governanceDegradedEscalationThreshold: Int
    let governanceUnhealthyEscalationThreshold: Int
    let governanceEscalationCooldownSeconds: TimeInterval
    let governanceSummaryLogIntervalSeconds: TimeInterval
    let governanceTransitionHistoryLimit: Int
    let governanceDomainSummaryLogIntervalSeconds: TimeInterval
    let governanceStaleStateTTLSeconds: TimeInterval
    let governanceDigestTrackerEnabled: Bool
    let governanceDigestTrackerHistoryLimit: Int
    let governanceDigestTrackerScoreDeltaThreshold: Int
    let governanceDigestTrackerDomainSummaryIntervalEvents: Int
    let governanceDigestTrackerDomainSummaryHistoryLimit: Int
    let governanceDigestAuditEnabled: Bool
    let governanceDigestAuditHistoryLimit: Int
    let governanceDigestAuditCriticalOnly: Bool
    let governanceDigestAuditSnapshotIntervalEvents: Int
    let governanceDigestAuditTrendWindowSize: Int

    static let defaultKeyPrefix = "muses:global:ratelimit"
    static let defaultConnectTimeoutSeconds: TimeInterval = 2
    static let defaultReadTimeoutSeconds: TimeInterval = 2
    static let defaultWriteTimeoutSeconds: TimeInterval = 2
    static let defaultFailureThreshold = 3
    static let defaultFailureCooldownSeconds: TimeInterval = 5
    static let defaultIdleSocketTTLSeconds: TimeInterval = 120
    static let defaultHealthRetentionTTLSeconds: TimeInterval = 600
    static let defaultMaxTrackedEndpoints = 5_000
    static let defaultEventHistoryLimit = 256
    static let defaultHealthMonitorEnabled = true
    static let defaultHealthMonitorIntervalSeconds: TimeInterval = 30
    static let defaultHealthMonitorUnhealthyWarnThreshold = 3
    static let defaultHealthMonitorStartupDelaySeconds: TimeInterval = 1
    static let defaultHealthMonitorIntervalJitterRatio = 0.15
    static let defaultHealthMonitorTransitionHistoryLimit = 128
    static let defaultGovernanceTrackerEnabled = true
    static let defaultGovernanceDecisionHistoryLimit = 128
    static let defaultGovernanceDegradedEscalationThreshold = 4
    static let defaultGovernanceUnhealthyEscalationThreshold = 1
    static let defaultGovernanceEscalationCooldownSeconds: TimeInterval = 30
    static let defaultGovernanceSummaryLogIntervalSeconds: TimeInterval = 120
    static let defaultGovernanceTransitionHistoryLimit = 128
    static let defaultGovernanceDomainSummaryLogIntervalSeconds: TimeInterval = 180
    static let defaultGovernanceStaleStateTTLSeconds: TimeInterval = 1_800
    static let defaultGovernanceDigestTrackerEnabled = true
    static let defaultGovernanceDigestTrackerHistoryLimit = 128
    static let defaultGovernanceDigestTrackerScoreDeltaThreshold = 15
    static let defaultGovernanceDigestTrackerDomainSummaryIntervalEvents = 20
    static let defaultGovernanceDigestTrackerDomainSummaryHistoryLimit = 64
    static let defaultGovernanceDigestAuditEnabled = true
    static let defaultGovernanceDigestAuditHistoryLimit = 256
    static let defaultGovernanceDigestAuditCriticalOnly = false
    static let defaultGovernanceDigestAuditSnapshotIntervalEvents = 25
    static let defaultGovernanceDigestAuditTrendWindowSize = 20

    static func fromEnvironment(
        redisURL: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_URL"),
        keyPrefix: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX"),
        connectTimeoutSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_CONNECT_TIMEOUT_SECONDS"),
        readTimeoutSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_READ_TIMEOUT_SECONDS"),
        writeTimeoutSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_WRITE_TIMEOUT_SECONDS"),
        failureThreshold: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_FAILURE_THRESHOLD"),
        failureCooldownSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_FAILURE_COOLDOWN_SECONDS"),
        idleSocketTTLSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_IDLE_SOCKET_TTL_SECONDS"),
        healthRetentionTTLSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_HEALTH_RETENTION_TTL_SECONDS"),
        maxTrackedEndpoints: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_MAX_TRACKED_ENDPOINTS"),
        eventHistoryLimit: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_EVENT_HISTORY_LIMIT"),
        healthMonitorEnabled: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_HEALTH_MONITOR_ENABLED"),
        healthMonitorIntervalSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_HEALTH_MONITOR_INTERVAL_SECONDS"),
        healthMonitorUnhealthyWarnThreshold: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_HEALTH_MONITOR_UNHEALTHY_WARN_THRESHOLD"),
        healthMonitorStartupDelaySeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_HEALTH_MONITOR_STARTUP_DELAY_SECONDS"),
        healthMonitorIntervalJitterRatio: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_HEALTH_MONITOR_INTERVAL_JITTER_RATIO"),
        healthMonitorTransitionHistoryLimit: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_HEALTH_MONITOR_TRANSITION_HISTORY_LIMIT"),
        governanceTrackerEnabled: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_TRACKER_ENABLED"),
        governanceDecisionHistoryLimit: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DECISION_HISTORY_LIMIT"),
        governanceDegradedEscalationThreshold: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DEGRADED_ESCALATION_THRESHOLD"),
        governanceUnhealthyEscalationThreshold: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_UNHEALTHY_ESCALATION_THRESHOLD"),
        governanceEscalationCooldownSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_ESCALATION_COOLDOWN_SECONDS"),
        governanceSummaryLogIntervalSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_SUMMARY_LOG_INTERVAL_SECONDS"),
        governanceTransitionHistoryLimit: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_TRANSITION_HISTORY_LIMIT"),
        governanceDomainSummaryLogIntervalSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DOMAIN_SUMMARY_LOG_INTERVAL_SECONDS"),
        governanceStaleStateTTLSeconds: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_STALE_STATE_TTL_SECONDS"),
        governanceDigestTrackerEnabled: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_ENABLED"),
        governanceDigestTrackerHistoryLimit: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_HISTORY_LIMIT"),
        governanceDigestTrackerScoreDeltaThreshold: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_SCORE_DELTA_THRESHOLD"),
        governanceDigestTrackerDomainSummaryIntervalEvents: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_DOMAIN_SUMMARY_INTERVAL_EVENTS"),
        governanceDigestTrackerDomainSummaryHistoryLimit: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_DOMAIN_SUMMARY_HISTORY_LIMIT"),
        governanceDigestAuditEnabled: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_ENABLED"),
        governanceDigestAuditHistoryLimit: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_HISTORY_LIMIT"),
        governanceDigestAuditCriticalOnly: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_CRITICAL_ONLY"),
        governanceDigestAuditSnapshotIntervalEvents: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_SNAPSHOT_INTERVAL_EVENTS"),
        governanceDigestAuditTrendWindowSize: String? = Environment.get("GLOBAL_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_TREND_WINDOW_SIZE")
    ) -> GlobalRateLimitRedisConfiguration? {
        guard let rawURL = redisURL?.trimmingCharacters(in: .whitespacesAndNewlines), rawURL.isEmpty == false else {
            return nil
        }

        let normalizedPrefix = keyPrefix?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? defaultKeyPrefix

        return GlobalRateLimitRedisConfiguration(
            url: rawURL,
            keyPrefix: normalizedPrefix,
            connectTimeoutSeconds: normalizedTimeout(
                connectTimeoutSeconds,
                fallback: defaultConnectTimeoutSeconds
            ),
            readTimeoutSeconds: normalizedTimeout(
                readTimeoutSeconds,
                fallback: defaultReadTimeoutSeconds
            ),
            writeTimeoutSeconds: normalizedTimeout(
                writeTimeoutSeconds,
                fallback: defaultWriteTimeoutSeconds
            ),
            failureThreshold: normalizedInteger(
                failureThreshold,
                fallback: defaultFailureThreshold
            ),
            failureCooldownSeconds: normalizedTimeout(
                failureCooldownSeconds,
                fallback: defaultFailureCooldownSeconds
            ),
            idleSocketTTLSeconds: normalizedTimeout(
                idleSocketTTLSeconds,
                fallback: defaultIdleSocketTTLSeconds
            ),
            healthRetentionTTLSeconds: normalizedTimeout(
                healthRetentionTTLSeconds,
                fallback: defaultHealthRetentionTTLSeconds
            ),
            maxTrackedEndpoints: normalizedInteger(
                maxTrackedEndpoints,
                fallback: defaultMaxTrackedEndpoints
            ),
            eventHistoryLimit: normalizedInteger(
                eventHistoryLimit,
                fallback: defaultEventHistoryLimit
            ),
            healthMonitorEnabled: normalizedBool(
                healthMonitorEnabled,
                fallback: defaultHealthMonitorEnabled
            ),
            healthMonitorIntervalSeconds: normalizedTimeout(
                healthMonitorIntervalSeconds,
                fallback: defaultHealthMonitorIntervalSeconds
            ),
            healthMonitorUnhealthyWarnThreshold: normalizedInteger(
                healthMonitorUnhealthyWarnThreshold,
                fallback: defaultHealthMonitorUnhealthyWarnThreshold
            ),
            healthMonitorStartupDelaySeconds: normalizedTimeout(
                healthMonitorStartupDelaySeconds,
                fallback: defaultHealthMonitorStartupDelaySeconds
            ),
            healthMonitorIntervalJitterRatio: normalizedDouble(
                healthMonitorIntervalJitterRatio,
                fallback: defaultHealthMonitorIntervalJitterRatio,
                min: 0,
                max: 0.50
            ),
            healthMonitorTransitionHistoryLimit: normalizedInteger(
                healthMonitorTransitionHistoryLimit,
                fallback: defaultHealthMonitorTransitionHistoryLimit
            ),
            governanceTrackerEnabled: normalizedBool(
                governanceTrackerEnabled,
                fallback: defaultGovernanceTrackerEnabled
            ),
            governanceDecisionHistoryLimit: normalizedInteger(
                governanceDecisionHistoryLimit,
                fallback: defaultGovernanceDecisionHistoryLimit
            ),
            governanceDegradedEscalationThreshold: normalizedInteger(
                governanceDegradedEscalationThreshold,
                fallback: defaultGovernanceDegradedEscalationThreshold
            ),
            governanceUnhealthyEscalationThreshold: normalizedInteger(
                governanceUnhealthyEscalationThreshold,
                fallback: defaultGovernanceUnhealthyEscalationThreshold
            ),
            governanceEscalationCooldownSeconds: normalizedTimeout(
                governanceEscalationCooldownSeconds,
                fallback: defaultGovernanceEscalationCooldownSeconds
            ),
            governanceSummaryLogIntervalSeconds: normalizedTimeout(
                governanceSummaryLogIntervalSeconds,
                fallback: defaultGovernanceSummaryLogIntervalSeconds
            ),
            governanceTransitionHistoryLimit: normalizedInteger(
                governanceTransitionHistoryLimit,
                fallback: defaultGovernanceTransitionHistoryLimit
            ),
            governanceDomainSummaryLogIntervalSeconds: normalizedTimeout(
                governanceDomainSummaryLogIntervalSeconds,
                fallback: defaultGovernanceDomainSummaryLogIntervalSeconds
            ),
            governanceStaleStateTTLSeconds: normalizedTimeout(
                governanceStaleStateTTLSeconds,
                fallback: defaultGovernanceStaleStateTTLSeconds
            ),
            governanceDigestTrackerEnabled: normalizedBool(
                governanceDigestTrackerEnabled,
                fallback: defaultGovernanceDigestTrackerEnabled
            ),
            governanceDigestTrackerHistoryLimit: normalizedInteger(
                governanceDigestTrackerHistoryLimit,
                fallback: defaultGovernanceDigestTrackerHistoryLimit
            ),
            governanceDigestTrackerScoreDeltaThreshold: normalizedInteger(
                governanceDigestTrackerScoreDeltaThreshold,
                fallback: defaultGovernanceDigestTrackerScoreDeltaThreshold
            ),
            governanceDigestTrackerDomainSummaryIntervalEvents: normalizedInteger(
                governanceDigestTrackerDomainSummaryIntervalEvents,
                fallback: defaultGovernanceDigestTrackerDomainSummaryIntervalEvents
            ),
            governanceDigestTrackerDomainSummaryHistoryLimit: normalizedInteger(
                governanceDigestTrackerDomainSummaryHistoryLimit,
                fallback: defaultGovernanceDigestTrackerDomainSummaryHistoryLimit
            ),
            governanceDigestAuditEnabled: normalizedBool(
                governanceDigestAuditEnabled,
                fallback: defaultGovernanceDigestAuditEnabled
            ),
            governanceDigestAuditHistoryLimit: normalizedInteger(
                governanceDigestAuditHistoryLimit,
                fallback: defaultGovernanceDigestAuditHistoryLimit
            ),
            governanceDigestAuditCriticalOnly: normalizedBool(
                governanceDigestAuditCriticalOnly,
                fallback: defaultGovernanceDigestAuditCriticalOnly
            ),
            governanceDigestAuditSnapshotIntervalEvents: normalizedInteger(
                governanceDigestAuditSnapshotIntervalEvents,
                fallback: defaultGovernanceDigestAuditSnapshotIntervalEvents,
                allowZero: true
            ),
            governanceDigestAuditTrendWindowSize: normalizedInteger(
                governanceDigestAuditTrendWindowSize,
                fallback: defaultGovernanceDigestAuditTrendWindowSize
            )
        )
    }

    private static func normalizedTimeout(
        _ raw: String?,
        fallback: TimeInterval
    ) -> TimeInterval {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              let seconds = TimeInterval(value),
              seconds > 0
        else {
            return fallback
        }
        return max(0.1, seconds)
    }

    private static func normalizedInteger(
        _ raw: String?,
        fallback: Int,
        allowZero: Bool = false
    ) -> Int {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              let parsed = Int(value)
        else {
            return fallback
        }

        if allowZero {
            guard parsed >= 0 else {
                return fallback
            }
            return parsed
        }

        guard parsed > 0 else {
            return fallback
        }
        return parsed
    }

    private static func normalizedBool(
        _ raw: String?,
        fallback: Bool
    ) -> Bool {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              normalized.isEmpty == false
        else {
            return fallback
        }

        switch normalized {
        case "1", "true", "yes", "on", "enabled":
            return true
        case "0", "false", "no", "off", "disabled":
            return false
        default:
            return fallback
        }
    }

    private static func normalizedDouble(
        _ raw: String?,
        fallback: Double,
        min: Double,
        max: Double
    ) -> Double {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              let parsed = Double(value)
        else {
            return fallback
        }
        return Swift.max(min, Swift.min(max, parsed))
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}

actor RedisGlobalRateLimitStore: GlobalRateLimitEvaluating {
    private let fallback: InMemoryRateLimitStore
    private let keyPrefix: String
    private let runtimeClient: RedisRuntimeClient
    private let endpoint: RedisRuntimeEndpoint?
    private let throttleCooldown: InMemoryRateLimitStore.ThrottleCooldownConfiguration

    init(
        keyPrefix: String = GlobalRateLimitRedisConfiguration.defaultKeyPrefix,
        endpoint: RedisRuntimeEndpoint?,
        fallback: InMemoryRateLimitStore = InMemoryRateLimitStore(),
        runtimeClient: RedisRuntimeClient = .shared,
        throttleCooldown: InMemoryRateLimitStore.ThrottleCooldownConfiguration = .disabled
    ) {
        self.keyPrefix = RateLimitRedisKeyScoping.normalizedPrefix(keyPrefix)
        self.fallback = fallback
        self.runtimeClient = runtimeClient
        self.endpoint = endpoint
        self.throttleCooldown = throttleCooldown
    }

    func evaluate(key: String, limit: Int, windowSeconds: Int, now: Date) async -> RateLimitDecision {
        let scoped = RateLimitRedisKeyScoping.scopedKey(prefix: keyPrefix, rawKey: key)
        guard let endpoint else {
            return await fallback.evaluate(key: scoped, limit: limit, windowSeconds: windowSeconds, now: now)
        }

        let effectiveLimit = max(1, limit)
        let window = max(1, windowSeconds)
        let cooldownKey = "\(scoped):cooldown"
        let streakKey = "\(scoped):streak"

        do {
            let result = try await RedisRateLimitScriptEngine.evaluate(
                runtimeClient: runtimeClient,
                endpoint: endpoint,
                bucketKey: scoped,
                streakKey: streakKey,
                cooldownKey: cooldownKey,
                limit: effectiveLimit,
                windowSeconds: window,
                cooldownThreshold: throttleCooldown.threshold,
                cooldownSeconds: Int(throttleCooldown.cooldownSeconds.rounded(.up))
            )

            if result.allowed == false {
                return RateLimitDecision(
                    allowed: false,
                    remaining: 0,
                    resetAt: now.addingTimeInterval(TimeInterval(result.resetAfterSeconds))
                )
            }

            return RateLimitDecision(
                allowed: true,
                remaining: result.remaining,
                resetAt: now.addingTimeInterval(TimeInterval(result.resetAfterSeconds))
            )
        } catch {
            return await fallback.evaluate(key: scoped, limit: effectiveLimit, windowSeconds: window, now: now)
        }
    }

    func cleanup(olderThan cutoff: Date, windowSeconds: Int) async {
        await fallback.cleanup(olderThan: cutoff, windowSeconds: windowSeconds)
    }

    private func safeWindowTTL(
        key: String,
        fallbackWindow: Int,
        endpoint: RedisRuntimeEndpoint
    ) async throws -> Int {
        let ttl = try await runtimeClient.ttl(key: key, endpoint: endpoint)
        if ttl > 0 {
            return ttl
        }
        _ = try await runtimeClient.expire(key: key, seconds: fallbackWindow, endpoint: endpoint)
        return fallbackWindow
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
        let fallbackStore = InMemoryRateLimitStore(
            throttleCooldown: InMemoryRateLimitStore.ThrottleCooldownConfiguration(
                threshold: AppConfig.RateLimit.throttleCooldownThreshold,
                cooldownSeconds: AppConfig.RateLimit.throttleCooldownSeconds
            )
        )

        switch configuredBackend() {
        case .inMemory:
            return fallbackStore
        case .redis:
            return makeRedisRequestedStore(logger: logger, fallback: fallbackStore)
        }
    }

    private static func makeRedisRequestedStore(
        logger: Logger,
        fallback: InMemoryRateLimitStore
    ) -> any GlobalRateLimitEvaluating {
        guard let config = GlobalRateLimitRedisConfiguration.fromEnvironment() else {
            logger.warning(
                "GLOBAL_RATE_LIMIT_BACKEND=redis requested without GLOBAL_RATE_LIMIT_REDIS_URL; falling back to in-memory store",
                metadata: [
                    "global_rate_limit_backend": .string("redis"),
                    "global_rate_limit_backend_effective": .string("in_memory"),
                    "global_rate_limit_backend_reason": .string("missing_redis_url"),
                    "global_rate_limit_throttle_cooldown_threshold": .string(String(AppConfig.RateLimit.throttleCooldownThreshold)),
                    "global_rate_limit_throttle_cooldown_seconds": .string(String(Int(AppConfig.RateLimit.throttleCooldownSeconds)))
                ]
            )
            return fallback
        }

        let diagnosticSnapshot = RedisRuntimeDiagnosticsMetadata.globalSnapshot(config: config)
        var metadata = RedisRuntimeDiagnosticsMetadata.metadataWithAdvisories(diagnosticSnapshot)
        metadata["global_rate_limit_throttle_cooldown_threshold"] = .string(String(AppConfig.RateLimit.throttleCooldownThreshold))
        metadata["global_rate_limit_throttle_cooldown_seconds"] = .string(String(Int(AppConfig.RateLimit.throttleCooldownSeconds)))

        let shouldWarn = RedisRuntimeDiagnosticsMetadata.shouldWarnForConfiguration(diagnosticSnapshot)
        logger.log(
            level: shouldWarn ? .warning : .notice,
            "Global Redis limiter backend requested; using native socket RESP adapter",
            metadata: metadata
        )
        let endpoint = try? RedisRuntimeEndpoint.parse(
            url: config.url,
            connectTimeout: config.connectTimeoutSeconds,
            readTimeout: config.readTimeoutSeconds,
            writeTimeout: config.writeTimeoutSeconds
        )
        let runtimeClient = RedisRuntimeClient(
            failurePolicy: RedisRuntimeClient.FailurePolicy(
                consecutiveFailureThreshold: config.failureThreshold,
                cooldownSeconds: config.failureCooldownSeconds
            ),
            maintenancePolicy: RedisRuntimeClient.MaintenancePolicy(
                idleSocketTTLSeconds: config.idleSocketTTLSeconds,
                healthRetentionTTLSeconds: config.healthRetentionTTLSeconds,
                maxTrackedEndpoints: config.maxTrackedEndpoints,
                eventHistoryLimit: config.eventHistoryLimit
            )
        )

        Task {
            await RedisRuntimeGovernanceTracker.shared.configure(
                domain: .global,
                endpoint: endpoint,
                policy: RedisRuntimeGovernanceTracker.Policy(
                    enabled: config.governanceTrackerEnabled,
                    decisionHistoryLimit: config.governanceDecisionHistoryLimit,
                    degradedEscalationThreshold: config.governanceDegradedEscalationThreshold,
                    unhealthyEscalationThreshold: config.governanceUnhealthyEscalationThreshold,
                    escalationCooldownSeconds: config.governanceEscalationCooldownSeconds,
                    summaryLogIntervalSeconds: config.governanceSummaryLogIntervalSeconds,
                    severityTransitionHistoryLimit: config.governanceTransitionHistoryLimit,
                    domainSummaryLogIntervalSeconds: config.governanceDomainSummaryLogIntervalSeconds,
                    staleStateTTLSeconds: config.governanceStaleStateTTLSeconds
                ),
                logger: logger
            )

            await RedisRuntimeGovernanceDigestTracker.shared.configure(
                domain: .global,
                endpoint: endpoint,
                policy: RedisRuntimeGovernanceDigestTracker.Policy(
                    enabled: config.governanceDigestTrackerEnabled,
                    historyLimit: config.governanceDigestTrackerHistoryLimit,
                    changeScoreDeltaThreshold: config.governanceDigestTrackerScoreDeltaThreshold,
                    domainSummaryIntervalEvents: config.governanceDigestTrackerDomainSummaryIntervalEvents,
                    domainSummaryHistoryLimit: config.governanceDigestTrackerDomainSummaryHistoryLimit
                ),
                logger: logger
            )

            await RedisRuntimeGovernanceDigestAuditTrail.shared.configure(
                domain: .global,
                policy: RedisRuntimeGovernanceDigestAuditTrail.Policy(
                    enabled: config.governanceDigestAuditEnabled,
                    historyLimit: config.governanceDigestAuditHistoryLimit,
                    criticalOnly: config.governanceDigestAuditCriticalOnly,
                    snapshotIntervalEvents: config.governanceDigestAuditSnapshotIntervalEvents,
                    trendWindowSize: config.governanceDigestAuditTrendWindowSize
                ),
                logger: logger
            )

            _ = await RedisRuntimeSelfTestRunner.run(
                domain: .global,
                runtimeClient: runtimeClient,
                endpoint: endpoint,
                logger: logger
            )

            await RedisRuntimeHealthMonitor.shared.start(
                domain: .global,
                endpoint: endpoint,
                runtimeClient: runtimeClient,
                logger: logger,
                policy: RedisRuntimeHealthMonitor.Policy(
                    enabled: config.healthMonitorEnabled,
                    intervalSeconds: config.healthMonitorIntervalSeconds,
                    unhealthyWarnThreshold: config.healthMonitorUnhealthyWarnThreshold,
                    startupDelaySeconds: config.healthMonitorStartupDelaySeconds,
                    intervalJitterRatio: config.healthMonitorIntervalJitterRatio,
                    transitionHistoryLimit: config.healthMonitorTransitionHistoryLimit
                )
            )
        }

        return RedisGlobalRateLimitStore(
            keyPrefix: config.keyPrefix,
            endpoint: endpoint,
            fallback: fallback,
            runtimeClient: runtimeClient,
            throttleCooldown: InMemoryRateLimitStore.ThrottleCooldownConfiguration(
                threshold: AppConfig.RateLimit.throttleCooldownThreshold,
                cooldownSeconds: AppConfig.RateLimit.throttleCooldownSeconds
            )
        )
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
