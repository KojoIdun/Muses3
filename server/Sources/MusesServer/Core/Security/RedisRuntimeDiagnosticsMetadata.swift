import Foundation
import Vapor

enum RedisLimiterDomain: String, Sendable {
    case auth
    case global

    var metadataPrefix: String {
        "\(rawValue)_rate_limit"
    }
}

struct RedisRuntimeConfigurationSnapshot: Sendable, Equatable {
    let domain: RedisLimiterDomain
    let backend: String
    let backendEffective: String
    let redisURL: String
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

    var metadata: Logger.Metadata {
        var metadata: Logger.Metadata = [
            "\(domain.metadataPrefix)_backend": .string(backend),
            "\(domain.metadataPrefix)_backend_effective": .string(backendEffective),
            "\(domain.metadataPrefix)_redis_url": .string(redisURL),
            "\(domain.metadataPrefix)_redis_key_prefix": .string(keyPrefix),
            "\(domain.metadataPrefix)_redis_connect_timeout_seconds": .string(String(connectTimeoutSeconds)),
            "\(domain.metadataPrefix)_redis_read_timeout_seconds": .string(String(readTimeoutSeconds)),
            "\(domain.metadataPrefix)_redis_write_timeout_seconds": .string(String(writeTimeoutSeconds)),
            "\(domain.metadataPrefix)_redis_failure_threshold": .string(String(failureThreshold)),
            "\(domain.metadataPrefix)_redis_failure_cooldown_seconds": .string(String(failureCooldownSeconds)),
            "\(domain.metadataPrefix)_redis_idle_socket_ttl_seconds": .string(String(idleSocketTTLSeconds)),
            "\(domain.metadataPrefix)_redis_health_retention_ttl_seconds": .string(String(healthRetentionTTLSeconds)),
            "\(domain.metadataPrefix)_redis_max_tracked_endpoints": .string(String(maxTrackedEndpoints)),
            "\(domain.metadataPrefix)_redis_event_history_limit": .string(String(eventHistoryLimit)),
            "\(domain.metadataPrefix)_redis_health_monitor_enabled": .string(healthMonitorEnabled ? "true" : "false"),
            "\(domain.metadataPrefix)_redis_health_monitor_interval_seconds": .string(String(healthMonitorIntervalSeconds)),
            "\(domain.metadataPrefix)_redis_health_monitor_unhealthy_warn_threshold": .string(String(healthMonitorUnhealthyWarnThreshold)),
            "\(domain.metadataPrefix)_redis_health_monitor_startup_delay_seconds": .string(String(healthMonitorStartupDelaySeconds)),
            "\(domain.metadataPrefix)_redis_health_monitor_interval_jitter_ratio": .string(String(healthMonitorIntervalJitterRatio)),
            "\(domain.metadataPrefix)_redis_health_monitor_transition_history_limit": .string(String(healthMonitorTransitionHistoryLimit)),
            "\(domain.metadataPrefix)_redis_governance_tracker_enabled": .string(governanceTrackerEnabled ? "true" : "false"),
            "\(domain.metadataPrefix)_redis_governance_decision_history_limit": .string(String(governanceDecisionHistoryLimit)),
            "\(domain.metadataPrefix)_redis_governance_degraded_escalation_threshold": .string(String(governanceDegradedEscalationThreshold)),
            "\(domain.metadataPrefix)_redis_governance_unhealthy_escalation_threshold": .string(String(governanceUnhealthyEscalationThreshold)),
            "\(domain.metadataPrefix)_redis_governance_escalation_cooldown_seconds": .string(String(governanceEscalationCooldownSeconds)),
            "\(domain.metadataPrefix)_redis_governance_summary_log_interval_seconds": .string(String(governanceSummaryLogIntervalSeconds)),
            "\(domain.metadataPrefix)_redis_governance_transition_history_limit": .string(String(governanceTransitionHistoryLimit)),
            "\(domain.metadataPrefix)_redis_governance_domain_summary_log_interval_seconds": .string(String(governanceDomainSummaryLogIntervalSeconds)),
            "\(domain.metadataPrefix)_redis_governance_stale_state_ttl_seconds": .string(String(governanceStaleStateTTLSeconds)),
            "\(domain.metadataPrefix)_redis_governance_digest_tracker_enabled": .string(governanceDigestTrackerEnabled ? "true" : "false"),
            "\(domain.metadataPrefix)_redis_governance_digest_tracker_history_limit": .string(String(governanceDigestTrackerHistoryLimit)),
            "\(domain.metadataPrefix)_redis_governance_digest_tracker_score_delta_threshold": .string(String(governanceDigestTrackerScoreDeltaThreshold)),
            "\(domain.metadataPrefix)_redis_governance_digest_tracker_domain_summary_interval_events": .string(String(governanceDigestTrackerDomainSummaryIntervalEvents)),
            "\(domain.metadataPrefix)_redis_governance_digest_tracker_domain_summary_history_limit": .string(String(governanceDigestTrackerDomainSummaryHistoryLimit)),
            "\(domain.metadataPrefix)_redis_governance_digest_audit_enabled": .string(governanceDigestAuditEnabled ? "true" : "false"),
            "\(domain.metadataPrefix)_redis_governance_digest_audit_history_limit": .string(String(governanceDigestAuditHistoryLimit)),
            "\(domain.metadataPrefix)_redis_governance_digest_audit_critical_only": .string(governanceDigestAuditCriticalOnly ? "true" : "false"),
            "\(domain.metadataPrefix)_redis_governance_digest_audit_snapshot_interval_events": .string(String(governanceDigestAuditSnapshotIntervalEvents)),
            "\(domain.metadataPrefix)_redis_governance_digest_audit_trend_window_size": .string(String(governanceDigestAuditTrendWindowSize))
        ]

        metadata["\(domain.metadataPrefix)_redis_timeout_profile"] = .string(timeoutProfile)
        metadata["\(domain.metadataPrefix)_redis_failure_profile"] = .string(failureProfile)
        metadata["\(domain.metadataPrefix)_redis_maintenance_profile"] = .string(maintenanceProfile)
        metadata["\(domain.metadataPrefix)_redis_monitor_profile"] = .string(monitorProfile)
        metadata["\(domain.metadataPrefix)_redis_governance_profile"] = .string(governanceProfile)
        metadata["\(domain.metadataPrefix)_redis_runtime_profile"] = .string(runtimeProfile)
        return metadata
    }

    var timeoutProfile: String {
        "connect=\(connectTimeoutSeconds),read=\(readTimeoutSeconds),write=\(writeTimeoutSeconds)"
    }

    var failureProfile: String {
        "threshold=\(failureThreshold),cooldown_seconds=\(failureCooldownSeconds)"
    }

    var maintenanceProfile: String {
        "idle_ttl=\(idleSocketTTLSeconds),health_ttl=\(healthRetentionTTLSeconds),max_endpoints=\(maxTrackedEndpoints),event_history=\(eventHistoryLimit)"
    }

    var runtimeProfile: String {
        "\(timeoutProfile);\(failureProfile);\(maintenanceProfile);\(monitorProfile);\(governanceProfile)"
    }

    var governanceProfile: String {
        "enabled=\(governanceTrackerEnabled),history=\(governanceDecisionHistoryLimit),degraded_threshold=\(governanceDegradedEscalationThreshold),unhealthy_threshold=\(governanceUnhealthyEscalationThreshold),cooldown_seconds=\(governanceEscalationCooldownSeconds),summary_interval=\(governanceSummaryLogIntervalSeconds),transition_history=\(governanceTransitionHistoryLimit),domain_summary_interval=\(governanceDomainSummaryLogIntervalSeconds),stale_state_ttl=\(governanceStaleStateTTLSeconds),digest_tracker_enabled=\(governanceDigestTrackerEnabled),digest_tracker_history=\(governanceDigestTrackerHistoryLimit),digest_tracker_score_delta=\(governanceDigestTrackerScoreDeltaThreshold),digest_domain_interval=\(governanceDigestTrackerDomainSummaryIntervalEvents),digest_domain_history=\(governanceDigestTrackerDomainSummaryHistoryLimit),digest_audit_enabled=\(governanceDigestAuditEnabled),digest_audit_history=\(governanceDigestAuditHistoryLimit),digest_audit_critical_only=\(governanceDigestAuditCriticalOnly),digest_audit_snapshot_interval=\(governanceDigestAuditSnapshotIntervalEvents),digest_audit_trend_window=\(governanceDigestAuditTrendWindowSize)"
    }

    var monitorProfile: String {
        "enabled=\(healthMonitorEnabled),interval_seconds=\(healthMonitorIntervalSeconds),warn_threshold=\(healthMonitorUnhealthyWarnThreshold),startup_delay=\(healthMonitorStartupDelaySeconds),jitter_ratio=\(healthMonitorIntervalJitterRatio),transition_history=\(healthMonitorTransitionHistoryLimit)"
    }
}

enum RedisRuntimeDiagnosticsMetadata {
    static func authSnapshot(
        config: AuthRateLimitRedisConfiguration
    ) -> RedisRuntimeConfigurationSnapshot {
        RedisRuntimeConfigurationSnapshot(
            domain: .auth,
            backend: "redis",
            backendEffective: "redis_socket_adapter",
            redisURL: config.url,
            keyPrefix: config.keyPrefix,
            connectTimeoutSeconds: config.connectTimeoutSeconds,
            readTimeoutSeconds: config.readTimeoutSeconds,
            writeTimeoutSeconds: config.writeTimeoutSeconds,
            failureThreshold: config.failureThreshold,
            failureCooldownSeconds: config.failureCooldownSeconds,
            idleSocketTTLSeconds: config.idleSocketTTLSeconds,
            healthRetentionTTLSeconds: config.healthRetentionTTLSeconds,
            maxTrackedEndpoints: config.maxTrackedEndpoints,
            eventHistoryLimit: config.eventHistoryLimit,
            healthMonitorEnabled: config.healthMonitorEnabled,
            healthMonitorIntervalSeconds: config.healthMonitorIntervalSeconds,
            healthMonitorUnhealthyWarnThreshold: config.healthMonitorUnhealthyWarnThreshold,
            healthMonitorStartupDelaySeconds: config.healthMonitorStartupDelaySeconds,
            healthMonitorIntervalJitterRatio: config.healthMonitorIntervalJitterRatio,
            healthMonitorTransitionHistoryLimit: config.healthMonitorTransitionHistoryLimit,
            governanceTrackerEnabled: config.governanceTrackerEnabled,
            governanceDecisionHistoryLimit: config.governanceDecisionHistoryLimit,
            governanceDegradedEscalationThreshold: config.governanceDegradedEscalationThreshold,
            governanceUnhealthyEscalationThreshold: config.governanceUnhealthyEscalationThreshold,
            governanceEscalationCooldownSeconds: config.governanceEscalationCooldownSeconds,
            governanceSummaryLogIntervalSeconds: config.governanceSummaryLogIntervalSeconds,
            governanceTransitionHistoryLimit: config.governanceTransitionHistoryLimit,
            governanceDomainSummaryLogIntervalSeconds: config.governanceDomainSummaryLogIntervalSeconds,
            governanceStaleStateTTLSeconds: config.governanceStaleStateTTLSeconds,
            governanceDigestTrackerEnabled: config.governanceDigestTrackerEnabled,
            governanceDigestTrackerHistoryLimit: config.governanceDigestTrackerHistoryLimit,
            governanceDigestTrackerScoreDeltaThreshold: config.governanceDigestTrackerScoreDeltaThreshold,
            governanceDigestTrackerDomainSummaryIntervalEvents: config.governanceDigestTrackerDomainSummaryIntervalEvents,
            governanceDigestTrackerDomainSummaryHistoryLimit: config.governanceDigestTrackerDomainSummaryHistoryLimit,
            governanceDigestAuditEnabled: config.governanceDigestAuditEnabled,
            governanceDigestAuditHistoryLimit: config.governanceDigestAuditHistoryLimit,
            governanceDigestAuditCriticalOnly: config.governanceDigestAuditCriticalOnly,
            governanceDigestAuditSnapshotIntervalEvents: config.governanceDigestAuditSnapshotIntervalEvents,
            governanceDigestAuditTrendWindowSize: config.governanceDigestAuditTrendWindowSize
        )
    }

    static func globalSnapshot(
        config: GlobalRateLimitRedisConfiguration
    ) -> RedisRuntimeConfigurationSnapshot {
        RedisRuntimeConfigurationSnapshot(
            domain: .global,
            backend: "redis",
            backendEffective: "redis_socket_adapter",
            redisURL: config.url,
            keyPrefix: config.keyPrefix,
            connectTimeoutSeconds: config.connectTimeoutSeconds,
            readTimeoutSeconds: config.readTimeoutSeconds,
            writeTimeoutSeconds: config.writeTimeoutSeconds,
            failureThreshold: config.failureThreshold,
            failureCooldownSeconds: config.failureCooldownSeconds,
            idleSocketTTLSeconds: config.idleSocketTTLSeconds,
            healthRetentionTTLSeconds: config.healthRetentionTTLSeconds,
            maxTrackedEndpoints: config.maxTrackedEndpoints,
            eventHistoryLimit: config.eventHistoryLimit,
            healthMonitorEnabled: config.healthMonitorEnabled,
            healthMonitorIntervalSeconds: config.healthMonitorIntervalSeconds,
            healthMonitorUnhealthyWarnThreshold: config.healthMonitorUnhealthyWarnThreshold,
            healthMonitorStartupDelaySeconds: config.healthMonitorStartupDelaySeconds,
            healthMonitorIntervalJitterRatio: config.healthMonitorIntervalJitterRatio,
            healthMonitorTransitionHistoryLimit: config.healthMonitorTransitionHistoryLimit,
            governanceTrackerEnabled: config.governanceTrackerEnabled,
            governanceDecisionHistoryLimit: config.governanceDecisionHistoryLimit,
            governanceDegradedEscalationThreshold: config.governanceDegradedEscalationThreshold,
            governanceUnhealthyEscalationThreshold: config.governanceUnhealthyEscalationThreshold,
            governanceEscalationCooldownSeconds: config.governanceEscalationCooldownSeconds,
            governanceSummaryLogIntervalSeconds: config.governanceSummaryLogIntervalSeconds,
            governanceTransitionHistoryLimit: config.governanceTransitionHistoryLimit,
            governanceDomainSummaryLogIntervalSeconds: config.governanceDomainSummaryLogIntervalSeconds,
            governanceStaleStateTTLSeconds: config.governanceStaleStateTTLSeconds,
            governanceDigestTrackerEnabled: config.governanceDigestTrackerEnabled,
            governanceDigestTrackerHistoryLimit: config.governanceDigestTrackerHistoryLimit,
            governanceDigestTrackerScoreDeltaThreshold: config.governanceDigestTrackerScoreDeltaThreshold,
            governanceDigestTrackerDomainSummaryIntervalEvents: config.governanceDigestTrackerDomainSummaryIntervalEvents,
            governanceDigestTrackerDomainSummaryHistoryLimit: config.governanceDigestTrackerDomainSummaryHistoryLimit,
            governanceDigestAuditEnabled: config.governanceDigestAuditEnabled,
            governanceDigestAuditHistoryLimit: config.governanceDigestAuditHistoryLimit,
            governanceDigestAuditCriticalOnly: config.governanceDigestAuditCriticalOnly,
            governanceDigestAuditSnapshotIntervalEvents: config.governanceDigestAuditSnapshotIntervalEvents,
            governanceDigestAuditTrendWindowSize: config.governanceDigestAuditTrendWindowSize
        )
    }

    static func mergedGlobalMetadata(
        config: GlobalRateLimitRedisConfiguration,
        throttleCooldownThreshold: Int,
        throttleCooldownSeconds: TimeInterval
    ) -> Logger.Metadata {
        var metadata = globalSnapshot(config: config).metadata
        metadata["global_rate_limit_throttle_cooldown_threshold"] = .string(String(throttleCooldownThreshold))
        metadata["global_rate_limit_throttle_cooldown_seconds"] = .string(String(Int(throttleCooldownSeconds)))
        return metadata
    }

    static func mergedAuthMetadata(
        config: AuthRateLimitRedisConfiguration
    ) -> Logger.Metadata {
        authSnapshot(config: config).metadata
    }

    static func compactDescription(
        _ snapshot: RedisRuntimeConfigurationSnapshot
    ) -> String {
        "domain=\(snapshot.domain.rawValue) backend=\(snapshot.backendEffective) key_prefix=\(snapshot.keyPrefix) \(snapshot.runtimeProfile)"
    }

    static func shouldWarnForConfiguration(
        _ snapshot: RedisRuntimeConfigurationSnapshot
    ) -> Bool {
        if snapshot.connectTimeoutSeconds < 0.25 || snapshot.readTimeoutSeconds < 0.25 || snapshot.writeTimeoutSeconds < 0.25 {
            return true
        }
        if snapshot.failureThreshold <= 1 {
            return true
        }
        if snapshot.maxTrackedEndpoints < 500 {
            return true
        }
        if snapshot.healthMonitorEnabled, snapshot.healthMonitorIntervalSeconds < 5 {
            return true
        }
        if snapshot.healthMonitorEnabled, snapshot.healthMonitorIntervalJitterRatio > 0.45 {
            return true
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceDecisionHistoryLimit < 32 {
            return true
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceDegradedEscalationThreshold <= 1 {
            return true
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceSummaryLogIntervalSeconds < 30 {
            return true
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceTransitionHistoryLimit < 32 {
            return true
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceDomainSummaryLogIntervalSeconds < 60 {
            return true
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceStaleStateTTLSeconds < 600 {
            return true
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerHistoryLimit < 32 {
            return true
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerScoreDeltaThreshold < 8 {
            return true
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerDomainSummaryIntervalEvents < 5 {
            return true
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerDomainSummaryHistoryLimit < 16 {
            return true
        }
        if snapshot.governanceDigestAuditEnabled, snapshot.governanceDigestAuditHistoryLimit < 64 {
            return true
        }
        if snapshot.governanceDigestAuditEnabled, snapshot.governanceDigestAuditSnapshotIntervalEvents > 0, snapshot.governanceDigestAuditSnapshotIntervalEvents < 5 {
            return true
        }
        if snapshot.governanceDigestAuditEnabled, snapshot.governanceDigestAuditTrendWindowSize < 5 {
            return true
        }
        return false
    }

    static func advisoryMessages(
        _ snapshot: RedisRuntimeConfigurationSnapshot
    ) -> [String] {
        var messages: [String] = []

        if snapshot.connectTimeoutSeconds < 0.25 {
            messages.append("very_low_connect_timeout")
        }
        if snapshot.readTimeoutSeconds < 0.25 {
            messages.append("very_low_read_timeout")
        }
        if snapshot.writeTimeoutSeconds < 0.25 {
            messages.append("very_low_write_timeout")
        }
        if snapshot.failureThreshold <= 1 {
            messages.append("aggressive_failure_threshold")
        }
        if snapshot.failureCooldownSeconds < 1 {
            messages.append("very_low_failure_cooldown")
        }
        if snapshot.maxTrackedEndpoints < 500 {
            messages.append("low_max_tracked_endpoints")
        }
        if snapshot.eventHistoryLimit < 64 {
            messages.append("low_event_history_limit")
        }
        if snapshot.healthMonitorEnabled == false {
            messages.append("health_monitor_disabled")
        }
        if snapshot.healthMonitorEnabled, snapshot.healthMonitorIntervalSeconds < 5 {
            messages.append("very_low_health_monitor_interval")
        }
        if snapshot.healthMonitorEnabled, snapshot.healthMonitorUnhealthyWarnThreshold <= 1 {
            messages.append("aggressive_health_monitor_warn_threshold")
        }
        if snapshot.healthMonitorEnabled, snapshot.healthMonitorStartupDelaySeconds > 30 {
            messages.append("very_high_health_monitor_startup_delay")
        }
        if snapshot.healthMonitorEnabled, snapshot.healthMonitorIntervalJitterRatio > 0.45 {
            messages.append("very_high_health_monitor_jitter")
        }
        if snapshot.healthMonitorEnabled, snapshot.healthMonitorTransitionHistoryLimit < 32 {
            messages.append("low_health_monitor_transition_history_limit")
        }
        if snapshot.governanceTrackerEnabled == false {
            messages.append("governance_tracker_disabled")
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceDecisionHistoryLimit < 32 {
            messages.append("low_governance_decision_history_limit")
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceDegradedEscalationThreshold <= 1 {
            messages.append("aggressive_governance_degraded_escalation")
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceEscalationCooldownSeconds < 10 {
            messages.append("very_low_governance_escalation_cooldown")
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceSummaryLogIntervalSeconds < 30 {
            messages.append("very_low_governance_summary_interval")
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceTransitionHistoryLimit < 32 {
            messages.append("low_governance_transition_history_limit")
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceDomainSummaryLogIntervalSeconds < 60 {
            messages.append("very_low_governance_domain_summary_interval")
        }
        if snapshot.governanceTrackerEnabled, snapshot.governanceStaleStateTTLSeconds < 600 {
            messages.append("very_low_governance_stale_state_ttl")
        }
        if snapshot.governanceDigestTrackerEnabled == false {
            messages.append("governance_digest_tracker_disabled")
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerHistoryLimit < 32 {
            messages.append("low_governance_digest_tracker_history_limit")
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerScoreDeltaThreshold < 8 {
            messages.append("aggressive_governance_digest_score_delta")
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerDomainSummaryIntervalEvents < 5 {
            messages.append("very_low_governance_digest_domain_summary_interval")
        }
        if snapshot.governanceDigestTrackerEnabled, snapshot.governanceDigestTrackerDomainSummaryHistoryLimit < 16 {
            messages.append("low_governance_digest_domain_summary_history_limit")
        }
        if snapshot.governanceDigestAuditEnabled == false {
            messages.append("governance_digest_audit_disabled")
        }
        if snapshot.governanceDigestAuditEnabled, snapshot.governanceDigestAuditHistoryLimit < 64 {
            messages.append("low_governance_digest_audit_history_limit")
        }
        if snapshot.governanceDigestAuditEnabled, snapshot.governanceDigestAuditSnapshotIntervalEvents == 0 {
            messages.append("governance_digest_audit_snapshot_disabled")
        }
        if snapshot.governanceDigestAuditEnabled, snapshot.governanceDigestAuditSnapshotIntervalEvents > 0, snapshot.governanceDigestAuditSnapshotIntervalEvents < 5 {
            messages.append("very_low_governance_digest_audit_snapshot_interval")
        }
        if snapshot.governanceDigestAuditEnabled, snapshot.governanceDigestAuditTrendWindowSize < 5 {
            messages.append("low_governance_digest_audit_trend_window")
        }

        return messages
    }

    static func metadataWithAdvisories(
        _ snapshot: RedisRuntimeConfigurationSnapshot
    ) -> Logger.Metadata {
        var metadata = snapshot.metadata
        let advisories = advisoryMessages(snapshot)
        metadata["\(snapshot.domain.metadataPrefix)_redis_advisory_count"] = .string(String(advisories.count))
        metadata["\(snapshot.domain.metadataPrefix)_redis_advisories"] = .array(advisories.map { .string($0) })
        metadata["\(snapshot.domain.metadataPrefix)_redis_warn_recommended"] = .string(shouldWarnForConfiguration(snapshot) ? "true" : "false")
        metadata["\(snapshot.domain.metadataPrefix)_redis_compact_description"] = .string(compactDescription(snapshot))
        return metadata
    }
}
