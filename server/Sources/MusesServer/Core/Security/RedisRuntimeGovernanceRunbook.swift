import Foundation
import Vapor

enum RedisRuntimeGovernanceRunbookPriority: String, Sendable {
    case low
    case medium
    case high
    case critical
}

struct RedisRuntimeGovernanceRunbookStep: Sendable, Equatable {
    let code: String
    let message: String
    let priority: RedisRuntimeGovernanceRunbookPriority
}

struct RedisRuntimeGovernanceRunbookPlan: Sendable, Equatable {
    let domain: RedisLimiterDomain
    let context: String
    let severity: RedisRuntimeGovernanceSeverity
    let action: RedisRuntimeGovernanceAction
    let steps: [RedisRuntimeGovernanceRunbookStep]

    var metadata: Logger.Metadata {
        [
            "redis_runtime_governance_runbook_domain": .string(domain.rawValue),
            "redis_runtime_governance_runbook_context": .string(context),
            "redis_runtime_governance_runbook_severity": .string(severity.rawValue),
            "redis_runtime_governance_runbook_action": .string(action.rawValue),
            "redis_runtime_governance_runbook_step_count": .string(String(steps.count)),
            "redis_runtime_governance_runbook_step_codes": .array(steps.map { .string($0.code) }),
            "redis_runtime_governance_runbook_step_priorities": .array(steps.map { .string($0.priority.rawValue) })
        ]
    }
}

enum RedisRuntimeGovernanceRunbook {
    static func buildPlan(
        decision: RedisRuntimeGovernanceDecision,
        trackerSnapshot: RedisRuntimeGovernanceTracker.Snapshot,
        domainSummary: RedisRuntimeGovernanceTracker.DomainSummary,
        domain: RedisLimiterDomain,
        context: String
    ) -> RedisRuntimeGovernanceRunbookPlan {
        var steps: [RedisRuntimeGovernanceRunbookStep] = []

        if decision.severity == .healthy {
            if trackerSnapshot.transitionCount > 5 {
                steps.append(
                    .init(
                        code: "observe_transition_churn",
                        message: "High recent severity churn detected; keep monitor intervals stable and review endpoint variance.",
                        priority: .low
                    )
                )
            }

            if domainSummary.degradedEndpointCount > 0 || domainSummary.unhealthyEndpointCount > 0 {
                steps.append(
                    .init(
                        code: "review_domain_mixed_health",
                        message: "Current endpoint is healthy but domain aggregate still has degraded/unhealthy endpoints.",
                        priority: .medium
                    )
                )
            }
        }

        if decision.severity == .degraded {
            steps.append(
                .init(
                    code: "inspect_runtime_snapshot",
                    message: "Inspect runtime snapshot counters (active sockets, failures, events) for emerging instability.",
                    priority: .medium
                )
            )

            if trackerSnapshot.consecutiveDegradedCount >= 3 {
                steps.append(
                    .init(
                        code: "tune_failure_cooldown",
                        message: "Sustained degraded state detected; consider increasing failure cooldown and monitor intervals.",
                        priority: .high
                    )
                )
            }

            if domainSummary.escalateRecommendedCount >= 2 {
                steps.append(
                    .init(
                        code: "review_domain_rollout_scope",
                        message: "Multiple endpoints are escalation-eligible; narrow rollout scope or rebalance traffic.",
                        priority: .high
                    )
                )
            }
        }

        if decision.severity == .unhealthy {
            steps.append(
                .init(
                    code: "verify_redis_connectivity",
                    message: "Verify Redis endpoint reachability/auth/select health outside app process.",
                    priority: .critical
                )
            )

            steps.append(
                .init(
                    code: "evaluate_fallback_bias",
                    message: "Bias traffic toward in-memory fallback while Redis runtime health is unstable.",
                    priority: .critical
                )
            )

            if trackerSnapshot.consecutiveUnhealthyCount >= 2 {
                steps.append(
                    .init(
                        code: "freeze_config_changes",
                        message: "Avoid additional runtime knob changes until unhealthy streak clears.",
                        priority: .high
                    )
                )
            }

            if domainSummary.unhealthyEndpointCount >= 2 {
                steps.append(
                    .init(
                        code: "declare_domain_incident",
                        message: "Multiple endpoints unhealthy; escalate to domain-level incident response.",
                        priority: .critical
                    )
                )
            }
        }

        if decision.reasons.contains(where: { $0.contains("self_test_ping_failed") }) {
            steps.append(
                .init(
                    code: "capture_ping_failure_diagnostics",
                    message: "Capture ping failure diagnostics (network path, DNS, ACL, auth) before retry cycles.",
                    priority: .high
                )
            )
        }

        if decision.reasons.contains(where: { $0.contains("monitor_not_running") }) {
            steps.append(
                .init(
                    code: "restart_health_monitor",
                    message: "Health monitor is not running; restart monitor task and verify policy enablement flags.",
                    priority: .high
                )
            )
        }

        if trackerSnapshot.lastUpdatedAt == nil {
            steps.append(
                .init(
                    code: "validate_tracker_updates",
                    message: "Governance tracker has not recorded updates yet; verify tracker initialization lifecycle.",
                    priority: .medium
                )
            )
        }

        if context == "startup_self_test", decision.severity != .healthy {
            steps.append(
                .init(
                    code: "gate_rollout_on_startup_health",
                    message: "Startup self-test is degraded/unhealthy; delay rollout expansion until baseline is stable.",
                    priority: .high
                )
            )
        }

        return RedisRuntimeGovernanceRunbookPlan(
            domain: domain,
            context: context,
            severity: decision.severity,
            action: decision.action,
            steps: deduplicatedSteps(steps)
        )
    }

    static func logPlan(
        _ plan: RedisRuntimeGovernanceRunbookPlan,
        logger: Logger,
        metadataPrefix: String
    ) {
        guard plan.steps.isEmpty == false else {
            return
        }

        var metadata = plan.metadata
        metadata["\(metadataPrefix)_redis_runtime_governance_runbook_step_messages"] = .array(
            plan.steps.map { .string($0.message) }
        )

        let highestPriority = plan.steps
             .map(\.priority)
             .max { priorityRank($0) < priorityRank($1) } ?? .low

        switch highestPriority {
        case .low:
            logger.notice("Redis runtime governance runbook plan", metadata: metadata)
        case .medium:
            logger.info("Redis runtime governance runbook plan", metadata: metadata)
        case .high:
            logger.warning("Redis runtime governance runbook plan", metadata: metadata)
        case .critical:
            logger.error("Redis runtime governance runbook plan", metadata: metadata)
        }
    }

    private static func deduplicatedSteps(
        _ steps: [RedisRuntimeGovernanceRunbookStep]
    ) -> [RedisRuntimeGovernanceRunbookStep] {
        var seen: Set<String> = []
        var unique: [RedisRuntimeGovernanceRunbookStep] = []
        unique.reserveCapacity(steps.count)

        for step in steps {
            if seen.insert(step.code).inserted {
                unique.append(step)
            }
        }

        return unique
    }

    private static func priorityRank(
        _ priority: RedisRuntimeGovernanceRunbookPriority
    ) -> Int {
        switch priority {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        case .critical: return 3
        }
    }
}
