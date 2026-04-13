import Foundation
import Vapor

actor RedisRuntimeGovernanceTracker {
    struct Policy: Sendable, Equatable {
        let enabled: Bool
        let decisionHistoryLimit: Int
        let degradedEscalationThreshold: Int
        let unhealthyEscalationThreshold: Int
        let escalationCooldownSeconds: TimeInterval
        let summaryLogIntervalSeconds: TimeInterval
        let severityTransitionHistoryLimit: Int

        static let disabled = Policy(
            enabled: false,
            decisionHistoryLimit: 0,
            degradedEscalationThreshold: 0,
            unhealthyEscalationThreshold: 0,
            escalationCooldownSeconds: 0,
            summaryLogIntervalSeconds: 0,
            severityTransitionHistoryLimit: 0
        )

        static let `default` = Policy(
            enabled: true,
            decisionHistoryLimit: 128,
            degradedEscalationThreshold: 4,
            unhealthyEscalationThreshold: 1,
            escalationCooldownSeconds: 30,
            summaryLogIntervalSeconds: 120,
            severityTransitionHistoryLimit: 128
        )

        var normalized: Policy {
            guard enabled else {
                return .disabled
            }

            return Policy(
                enabled: true,
                decisionHistoryLimit: max(16, decisionHistoryLimit),
                degradedEscalationThreshold: max(1, degradedEscalationThreshold),
                unhealthyEscalationThreshold: max(1, unhealthyEscalationThreshold),
                escalationCooldownSeconds: max(0, escalationCooldownSeconds),
                summaryLogIntervalSeconds: max(15, summaryLogIntervalSeconds),
                severityTransitionHistoryLimit: max(16, severityTransitionHistoryLimit)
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

    struct SeverityTransitionEvent: Sendable, Equatable {
        let monitorKey: String
        let domain: RedisLimiterDomain
        let from: RedisRuntimeGovernanceSeverity?
        let to: RedisRuntimeGovernanceSeverity
        let context: String
        let date: Date
    }

    struct Snapshot: Sendable, Equatable {
        let monitorKey: String
        let policyEnabled: Bool
        let decisionCount: Int
        let transitionCount: Int
        let consecutiveDegradedCount: Int
        let consecutiveUnhealthyCount: Int
        let lastSeverity: RedisRuntimeGovernanceSeverity?
        let lastEscalationAt: Date?
        let lastSummaryAt: Date?
        let escalateRecommended: Bool

        var metadata: Logger.Metadata {
            [
                "redis_runtime_governance_decision_count": .string(String(decisionCount)),
                "redis_runtime_governance_transition_count": .string(String(transitionCount)),
                "redis_runtime_governance_consecutive_degraded": .string(String(consecutiveDegradedCount)),
                "redis_runtime_governance_consecutive_unhealthy": .string(String(consecutiveUnhealthyCount)),
                "redis_runtime_governance_last_severity": .string(lastSeverity?.rawValue ?? "unknown"),
                "redis_runtime_governance_last_escalation_at": .string(lastEscalationAt?.ISO8601Format() ?? "never"),
                "redis_runtime_governance_last_summary_at": .string(lastSummaryAt?.ISO8601Format() ?? "never"),
                "redis_runtime_governance_escalate_recommended": .string(escalateRecommended ? "true" : "false")
            ]
        }
    }

    private struct State: Sendable {
        var policy: Policy
        var events: [DecisionEvent]
        var severityTransitions: [SeverityTransitionEvent]
        var consecutiveDegradedCount: Int
        var consecutiveUnhealthyCount: Int
        var lastSeverity: RedisRuntimeGovernanceSeverity?
        var lastEscalationAt: Date?
        var lastSummaryAt: Date?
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
        let existingTransitions = states[key]?.severityTransitions ?? []

        states[key] = State(
            policy: normalized,
            events: Array(existingEvents.suffix(normalized.decisionHistoryLimit)),
            severityTransitions: Array(existingTransitions.suffix(normalized.severityTransitionHistoryLimit)),
            consecutiveDegradedCount: 0,
            consecutiveUnhealthyCount: 0,
            lastSeverity: nil,
            lastEscalationAt: nil,
            lastSummaryAt: nil
        )

        logger.notice(
            "Redis runtime governance tracker configured",
            metadata: [
                "\(domain.metadataPrefix)_redis_runtime_governance_tracker_enabled": .string("true"),
                "\(domain.metadataPrefix)_redis_runtime_governance_key": .string(key),
                "\(domain.metadataPrefix)_redis_runtime_governance_history_limit": .string(String(normalized.decisionHistoryLimit)),
                "\(domain.metadataPrefix)_redis_runtime_governance_degraded_escalation_threshold": .string(String(normalized.degradedEscalationThreshold)),
                "\(domain.metadataPrefix)_redis_runtime_governance_unhealthy_escalation_threshold": .string(String(normalized.unhealthyEscalationThreshold)),
                "\(domain.metadataPrefix)_redis_runtime_governance_escalation_cooldown_seconds": .string(String(normalized.escalationCooldownSeconds)),
                "\(domain.metadataPrefix)_redis_runtime_governance_summary_interval_seconds": .string(String(normalized.summaryLogIntervalSeconds)),
                "\(domain.metadataPrefix)_redis_runtime_governance_transition_history_limit": .string(String(normalized.severityTransitionHistoryLimit))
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

        let now = Date()
        let event = DecisionEvent(
            monitorKey: key,
            domain: domain,
            context: context,
            date: now,
            severity: decision.severity,
            action: decision.action,
            reasons: decision.reasons
        )
        state.events.append(event)
        if state.events.count > state.policy.decisionHistoryLimit {
            state.events = Array(state.events.suffix(state.policy.decisionHistoryLimit))
        }

        if state.lastSeverity != decision.severity {
            let transition = SeverityTransitionEvent(
                monitorKey: key,
                domain: domain,
                from: state.lastSeverity,
                to: decision.severity,
                context: context,
                date: now
            )
            state.severityTransitions.append(transition)
            if state.severityTransitions.count > state.policy.severityTransitionHistoryLimit {
                state.severityTransitions = Array(state.severityTransitions.suffix(state.policy.severityTransitionHistoryLimit))
            }

            logger.log(
                level: decision.severity == .healthy ? .notice : .warning,
                "Redis runtime governance severity changed",
                metadata: [
                    "\(domain.metadataPrefix)_redis_runtime_governance_key": .string(key),
                    "\(domain.metadataPrefix)_redis_runtime_governance_context": .string(context),
                    "\(domain.metadataPrefix)_redis_runtime_governance_previous_severity": .string(state.lastSeverity?.rawValue ?? "unknown"),
                    "\(domain.metadataPrefix)_redis_runtime_governance_current_severity": .string(decision.severity.rawValue)
                ]
            )
        }

        state.lastSeverity = decision.severity

        let shouldEscalate = state.consecutiveUnhealthyCount >= state.policy.unhealthyEscalationThreshold
            || state.consecutiveDegradedCount >= state.policy.degradedEscalationThreshold

        if shouldEscalate, shouldEmitEscalation(now: now, state: state) {
            state.lastEscalationAt = now
            logger.warning(
                "Redis runtime governance escalation threshold reached",
                metadata: [
                    "\(domain.metadataPrefix)_redis_runtime_governance_key": .string(key),
                    "\(domain.metadataPrefix)_redis_runtime_governance_context": .string(context),
                    "\(domain.metadataPrefix)_redis_runtime_governance_consecutive_degraded": .string(String(state.consecutiveDegradedCount)),
                    "\(domain.metadataPrefix)_redis_runtime_governance_consecutive_unhealthy": .string(String(state.consecutiveUnhealthyCount)),
                    "\(domain.metadataPrefix)_redis_runtime_governance_degraded_escalation_threshold": .string(String(state.policy.degradedEscalationThreshold)),
                    "\(domain.metadataPrefix)_redis_runtime_governance_unhealthy_escalation_threshold": .string(String(state.policy.unhealthyEscalationThreshold)),
                    "\(domain.metadataPrefix)_redis_runtime_governance_escalation_cooldown_seconds": .string(String(state.policy.escalationCooldownSeconds))
                ]
            )
        }

        if shouldEmitSummary(now: now, state: state) {
            state.lastSummaryAt = now
            let snapshot = snapshotForState(monitorKey: key, state: state)
            var metadata = snapshot.metadata
            metadata["\(domain.metadataPrefix)_redis_runtime_governance_key"] = .string(key)
            metadata["\(domain.metadataPrefix)_redis_runtime_governance_context"] = .string(context)
            logger.notice(
                "Redis runtime governance periodic summary",
                metadata: metadata
            )
        }

        states[key] = state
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
                transitionCount: 0,
                consecutiveDegradedCount: 0,
                consecutiveUnhealthyCount: 0,
                lastSeverity: nil,
                lastEscalationAt: nil,
                lastSummaryAt: nil,
                escalateRecommended: false
            )
        }

        return snapshotForState(monitorKey: key, state: state)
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

    func recentSeverityTransitions(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        limit: Int = 20
    ) -> [SeverityTransitionEvent] {
        let key = Self.monitorKey(domain: domain, endpoint: endpoint)
        guard let state = states[key] else {
            return []
        }
        let bounded = max(1, min(limit, state.policy.severityTransitionHistoryLimit))
        return Array(state.severityTransitions.suffix(bounded))
    }

    private func snapshotForState(
        monitorKey: String,
        state: State
    ) -> Snapshot {
        let escalate = state.consecutiveDegradedCount >= state.policy.degradedEscalationThreshold
            || state.consecutiveUnhealthyCount >= state.policy.unhealthyEscalationThreshold
        return Snapshot(
            monitorKey: monitorKey,
            policyEnabled: true,
            decisionCount: state.events.count,
            transitionCount: state.severityTransitions.count,
            consecutiveDegradedCount: state.consecutiveDegradedCount,
            consecutiveUnhealthyCount: state.consecutiveUnhealthyCount,
            lastSeverity: state.lastSeverity,
            lastEscalationAt: state.lastEscalationAt,
            lastSummaryAt: state.lastSummaryAt,
            escalateRecommended: escalate
        )
    }

    private func shouldEmitEscalation(
        now: Date,
        state: State
    ) -> Bool {
        guard state.policy.escalationCooldownSeconds > 0 else {
            return true
        }

        guard let lastEscalationAt = state.lastEscalationAt else {
            return true
        }

        return now.timeIntervalSince(lastEscalationAt) >= state.policy.escalationCooldownSeconds
    }

    private func shouldEmitSummary(
        now: Date,
        state: State
    ) -> Bool {
        guard state.policy.summaryLogIntervalSeconds > 0 else {
            return false
        }

        guard let lastSummaryAt = state.lastSummaryAt else {
            return true
        }

        return now.timeIntervalSince(lastSummaryAt) >= state.policy.summaryLogIntervalSeconds
    }

    static func monitorKey(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?
    ) -> String {
        RedisRuntimeHealthMonitor.monitorKey(domain: domain, endpoint: endpoint)
    }
}
