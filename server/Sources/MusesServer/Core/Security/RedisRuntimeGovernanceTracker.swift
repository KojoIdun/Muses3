import Foundation
import Vapor

actor RedisRuntimeGovernanceTracker {
    struct Policy: Sendable, Equatable {
        let enabled: Bool
        let decisionHistoryLimit: Int
        let degradedEscalationThreshold: Int
        let unhealthyEscalationThreshold: Int

        static let disabled = Policy(
            enabled: false,
            decisionHistoryLimit: 0,
            degradedEscalationThreshold: 0,
            unhealthyEscalationThreshold: 0
        )

        static let `default` = Policy(
            enabled: true,
            decisionHistoryLimit: 128,
            degradedEscalationThreshold: 4,
            unhealthyEscalationThreshold: 1
        )

        var normalized: Policy {
            guard enabled else {
                return .disabled
            }

            return Policy(
                enabled: true,
                decisionHistoryLimit: max(16, decisionHistoryLimit),
                degradedEscalationThreshold: max(1, degradedEscalationThreshold),
                unhealthyEscalationThreshold: max(1, unhealthyEscalationThreshold)
            )
        }
    }

    struct DecisionEvent: Sendable, Equatable {
        let monitorKey: String
        let domain: RedisLimiterDomain
        let context: String
        let date: Date
        let severity: RedisRuntimeGovernanceSeverity
        let action: RedisRuntimeGovernanceAction
        let reasons: [String]
    }

    struct Snapshot: Sendable, Equatable {
        let monitorKey: String
        let policyEnabled: Bool
        let decisionCount: Int
        let consecutiveDegradedCount: Int
        let consecutiveUnhealthyCount: Int
        let lastSeverity: RedisRuntimeGovernanceSeverity?
        let escalateRecommended: Bool
    }

    private struct State: Sendable {
        var policy: Policy
        var events: [DecisionEvent]
        var consecutiveDegradedCount: Int
        var consecutiveUnhealthyCount: Int
        var lastSeverity: RedisRuntimeGovernanceSeverity?
    }

    static let shared = RedisRuntimeGovernanceTracker()

    private var states: [String: State] = [:]

    func configure(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        policy: Policy,
        logger: Logger
    ) {
        let key = Self.monitorKey(domain: domain, endpoint: endpoint)
        let normalized = policy.normalized

        if normalized.enabled == false {
            states[key] = nil
            logger.notice(
                "Redis runtime governance tracker disabled",
                metadata: [
                    "\(domain.metadataPrefix)_redis_runtime_governance_tracker_enabled": .string("false"),
                    "\(domain.metadataPrefix)_redis_runtime_governance_key": .string(key)
                ]
            )
            return
        }

        let existingEvents = states[key]?.events ?? []
        states[key] = State(
            policy: normalized,
            events: Array(existingEvents.suffix(normalized.decisionHistoryLimit)),
            consecutiveDegradedCount: 0,
            consecutiveUnhealthyCount: 0,
            lastSeverity: nil
        )

        logger.notice(
            "Redis runtime governance tracker configured",
            metadata: [
                "\(domain.metadataPrefix)_redis_runtime_governance_tracker_enabled": .string("true"),
                "\(domain.metadataPrefix)_redis_runtime_governance_key": .string(key),
                "\(domain.metadataPrefix)_redis_runtime_governance_history_limit": .string(String(normalized.decisionHistoryLimit)),
                "\(domain.metadataPrefix)_redis_runtime_governance_degraded_escalation_threshold": .string(String(normalized.degradedEscalationThreshold)),
                "\(domain.metadataPrefix)_redis_runtime_governance_unhealthy_escalation_threshold": .string(String(normalized.unhealthyEscalationThreshold))
            ]
        )
    }

    func record(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        context: String,
        decision: RedisRuntimeGovernanceDecision,
        logger: Logger
    ) {
        let key = Self.monitorKey(domain: domain, endpoint: endpoint)
        guard var state = states[key], state.policy.enabled else {
            return
        }

        switch decision.severity {
        case .healthy:
            state.consecutiveDegradedCount = 0
            state.consecutiveUnhealthyCount = 0
        case .degraded:
            state.consecutiveDegradedCount += 1
            state.consecutiveUnhealthyCount = 0
        case .unhealthy:
            state.consecutiveUnhealthyCount += 1
            state.consecutiveDegradedCount += 1
        }

        let event = DecisionEvent(
            monitorKey: key,
            domain: domain,
            context: context,
            date: Date(),
            severity: decision.severity,
            action: decision.action,
            reasons: decision.reasons
        )
        state.events.append(event)
        if state.events.count > state.policy.decisionHistoryLimit {
            state.events = Array(state.events.suffix(state.policy.decisionHistoryLimit))
        }
        state.lastSeverity = decision.severity
        states[key] = state

        let shouldEscalate = state.consecutiveUnhealthyCount >= state.policy.unhealthyEscalationThreshold
            || state.consecutiveDegradedCount >= state.policy.degradedEscalationThreshold
        if shouldEscalate {
            logger.warning(
                "Redis runtime governance escalation threshold reached",
                metadata: [
                    "\(domain.metadataPrefix)_redis_runtime_governance_key": .string(key),
                    "\(domain.metadataPrefix)_redis_runtime_governance_context": .string(context),
                    "\(domain.metadataPrefix)_redis_runtime_governance_consecutive_degraded": .string(String(state.consecutiveDegradedCount)),
                    "\(domain.metadataPrefix)_redis_runtime_governance_consecutive_unhealthy": .string(String(state.consecutiveUnhealthyCount)),
                    "\(domain.metadataPrefix)_redis_runtime_governance_degraded_escalation_threshold": .string(String(state.policy.degradedEscalationThreshold)),
                    "\(domain.metadataPrefix)_redis_runtime_governance_unhealthy_escalation_threshold": .string(String(state.policy.unhealthyEscalationThreshold))
                ]
            )
        }
    }

    func snapshot(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?
    ) -> Snapshot {
        let key = Self.monitorKey(domain: domain, endpoint: endpoint)
        guard let state = states[key] else {
            return Snapshot(
                monitorKey: key,
                policyEnabled: false,
                decisionCount: 0,
                consecutiveDegradedCount: 0,
                consecutiveUnhealthyCount: 0,
                lastSeverity: nil,
                escalateRecommended: false
            )
        }

        let escalate = state.consecutiveDegradedCount >= state.policy.degradedEscalationThreshold
            || state.consecutiveUnhealthyCount >= state.policy.unhealthyEscalationThreshold
        return Snapshot(
            monitorKey: key,
            policyEnabled: true,
            decisionCount: state.events.count,
            consecutiveDegradedCount: state.consecutiveDegradedCount,
            consecutiveUnhealthyCount: state.consecutiveUnhealthyCount,
            lastSeverity: state.lastSeverity,
            escalateRecommended: escalate
        )
    }

    func recentEvents(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        limit: Int = 20
    ) -> [DecisionEvent] {
        let key = Self.monitorKey(domain: domain, endpoint: endpoint)
        guard let state = states[key] else {
            return []
        }
        let bounded = max(1, min(limit, state.policy.decisionHistoryLimit))
        return Array(state.events.suffix(bounded))
    }

    static func monitorKey(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?
    ) -> String {
        RedisRuntimeHealthMonitor.monitorKey(domain: domain, endpoint: endpoint)
    }
}
