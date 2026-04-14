import Foundation
import Vapor

enum AuthRateLimitBackend: Equatable {
    case inMemory
    case redis
}

struct AuthRateLimitRedisConfiguration: Equatable {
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

    static let defaultKeyPrefix = "muses:auth:ratelimit"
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
        redisURL: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_URL"),
        keyPrefix: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX"),
        connectTimeoutSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_CONNECT_TIMEOUT_SECONDS"),
        readTimeoutSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_READ_TIMEOUT_SECONDS"),
        writeTimeoutSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_WRITE_TIMEOUT_SECONDS"),
        failureThreshold: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_FAILURE_THRESHOLD"),
        failureCooldownSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_FAILURE_COOLDOWN_SECONDS"),
        idleSocketTTLSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_IDLE_SOCKET_TTL_SECONDS"),
        healthRetentionTTLSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_HEALTH_RETENTION_TTL_SECONDS"),
        maxTrackedEndpoints: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_MAX_TRACKED_ENDPOINTS"),
        eventHistoryLimit: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_EVENT_HISTORY_LIMIT"),
        healthMonitorEnabled: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_HEALTH_MONITOR_ENABLED"),
        healthMonitorIntervalSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_HEALTH_MONITOR_INTERVAL_SECONDS"),
        healthMonitorUnhealthyWarnThreshold: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_HEALTH_MONITOR_UNHEALTHY_WARN_THRESHOLD"),
        healthMonitorStartupDelaySeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_HEALTH_MONITOR_STARTUP_DELAY_SECONDS"),
        healthMonitorIntervalJitterRatio: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_HEALTH_MONITOR_INTERVAL_JITTER_RATIO"),
        healthMonitorTransitionHistoryLimit: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_HEALTH_MONITOR_TRANSITION_HISTORY_LIMIT"),
        governanceTrackerEnabled: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_TRACKER_ENABLED"),
        governanceDecisionHistoryLimit: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DECISION_HISTORY_LIMIT"),
        governanceDegradedEscalationThreshold: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DEGRADED_ESCALATION_THRESHOLD"),
        governanceUnhealthyEscalationThreshold: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_UNHEALTHY_ESCALATION_THRESHOLD"),
        governanceEscalationCooldownSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_ESCALATION_COOLDOWN_SECONDS"),
        governanceSummaryLogIntervalSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_SUMMARY_LOG_INTERVAL_SECONDS"),
        governanceTransitionHistoryLimit: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_TRANSITION_HISTORY_LIMIT"),
        governanceDomainSummaryLogIntervalSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DOMAIN_SUMMARY_LOG_INTERVAL_SECONDS"),
        governanceStaleStateTTLSeconds: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_STALE_STATE_TTL_SECONDS"),
        governanceDigestTrackerEnabled: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_ENABLED"),
        governanceDigestTrackerHistoryLimit: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_HISTORY_LIMIT"),
        governanceDigestTrackerScoreDeltaThreshold: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_SCORE_DELTA_THRESHOLD"),
        governanceDigestTrackerDomainSummaryIntervalEvents: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_DOMAIN_SUMMARY_INTERVAL_EVENTS"),
        governanceDigestTrackerDomainSummaryHistoryLimit: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_TRACKER_DOMAIN_SUMMARY_HISTORY_LIMIT"),
        governanceDigestAuditEnabled: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_ENABLED"),
        governanceDigestAuditHistoryLimit: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_HISTORY_LIMIT"),
        governanceDigestAuditCriticalOnly: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_CRITICAL_ONLY"),
        governanceDigestAuditSnapshotIntervalEvents: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_SNAPSHOT_INTERVAL_EVENTS"),
        governanceDigestAuditTrendWindowSize: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_GOVERNANCE_DIGEST_AUDIT_TREND_WINDOW_SIZE")
    ) -> AuthRateLimitRedisConfiguration? {
        guard let rawURL = redisURL?.trimmingCharacters(in: .whitespacesAndNewlines), rawURL.isEmpty == false else {
            return nil
        }

        let normalizedPrefix = keyPrefix?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? defaultKeyPrefix

        return AuthRateLimitRedisConfiguration(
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

enum AuthRateLimitBackendSelector {
    static func configuredBackend(_ raw: String?) -> AuthRateLimitBackend {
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

    static func configuredBackend() -> AuthRateLimitBackend {
        configuredBackend(Environment.get("AUTH_RATE_LIMIT_BACKEND"))
    }

    static func makeStore(logger: Logger) -> any AuthRateLimitEvaluating {
        let baseStore = AuthRateLimitStore(
            maxTrackedKeys: AppConfig.Auth.RateLimit.maxTrackedKeys,
            maxTimestampsPerKey: AppConfig.Auth.RateLimit.maxTimestampsPerKey,
            throttleCooldown: AuthRateLimitStore.ThrottleCooldownConfiguration(
                threshold: AppConfig.Auth.RateLimit.throttleCooldownThreshold,
                cooldownSeconds: AppConfig.Auth.RateLimit.throttleCooldownSeconds
            )
        )

        switch configuredBackend() {
        case .inMemory:
            return baseStore
        case .redis:
            return makeRedisRequestedStore(logger: logger, fallback: baseStore)
        }
    }

    private static func makeRedisRequestedStore(
        logger: Logger,
        fallback: AuthRateLimitStore
    ) -> any AuthRateLimitEvaluating {
        guard let config = AuthRateLimitRedisConfiguration.fromEnvironment() else {
            logger.warning(
                "AUTH_RATE_LIMIT_BACKEND=redis requested without AUTH_RATE_LIMIT_REDIS_URL; falling back to in-memory store",
                metadata: [
                    "auth_rate_limit_backend": .string("redis"),
                    "auth_rate_limit_backend_effective": .string("in_memory"),
                    "auth_rate_limit_backend_reason": .string("missing_redis_url")
                ]
            )
            return fallback
        }

        let diagnosticSnapshot = RedisRuntimeDiagnosticsMetadata.authSnapshot(config: config)
        let metadata = RedisRuntimeDiagnosticsMetadata.metadataWithAdvisories(diagnosticSnapshot)
        let shouldWarn = RedisRuntimeDiagnosticsMetadata.shouldWarnForConfiguration(diagnosticSnapshot)
        logger.log(
            level: shouldWarn ? .warning : .notice,
            "AUTH rate-limit Redis backend requested; using native socket RESP adapter",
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
                domain: .auth,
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
                domain: .auth,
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
                domain: .auth,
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
                domain: .auth,
                runtimeClient: runtimeClient,
                endpoint: endpoint,
                logger: logger
            )

            await RedisRuntimeHealthMonitor.shared.start(
                domain: .auth,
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

        return RedisAuthRateLimitStore(
            endpoint: endpoint,
            keyPrefix: config.keyPrefix,
            fallback: fallback,
            runtimeClient: runtimeClient,
            throttleCooldown: AuthRateLimitStore.ThrottleCooldownConfiguration(
                threshold: AppConfig.Auth.RateLimit.throttleCooldownThreshold,
                cooldownSeconds: AppConfig.Auth.RateLimit.throttleCooldownSeconds
            )
        )
    }
}
