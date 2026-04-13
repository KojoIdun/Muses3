import Foundation
import Vapor

enum RedisRuntimeGovernanceSeverity: String, Sendable {
    case healthy
    case degraded
    case unhealthy
}

enum RedisRuntimeGovernanceAction: String, Sendable {
    case continueNormal
    case observeAndTune
    case evaluateFallbackBias
}

struct RedisRuntimeGovernanceDecision: Sendable, Equatable {
    let severity: RedisRuntimeGovernanceSeverity
    let action: RedisRuntimeGovernanceAction
    let reasons: [String]

    var metadata: Logger.Metadata {
        [
            "redis_runtime_governance_severity": .string(severity.rawValue),
            "redis_runtime_governance_action": .string(action.rawValue),
            "redis_runtime_governance_reason_count": .string(String(reasons.count)),
            "redis_runtime_governance_reasons": .array(reasons.map { .string($0) })
        ]
    }
}

struct RedisRuntimeGovernanceInputs: Sendable {
    let runtimeSnapshot: RedisRuntimeClient.RuntimeSnapshot
    let monitorSnapshot: RedisRuntimeHealthMonitor.Snapshot?
    let selfTestReport: RedisRuntimeSelfTestReport?
}

enum RedisRuntimeGovernancePolicy {
    static func evaluate(
        _ inputs: RedisRuntimeGovernanceInputs
    ) -> RedisRuntimeGovernanceDecision {
        let runtime = inputs.runtimeSnapshot
        let monitor = inputs.monitorSnapshot
        let selfTest = inputs.selfTestReport

        var reasons: [String] = []
        var degradedSignals = 0
        var unhealthySignals = 0

        if runtime.coolingDownEndpointCount > 0 {
            reasons.append("cooling_down_endpoints=\(runtime.coolingDownEndpointCount)")
            degradedSignals += 1
        }

        if runtime.totalFailures > runtime.totalSuccesses, runtime.totalFailures > 10 {
            reasons.append("failure_volume_exceeds_successes")
            degradedSignals += 1
        }

        if runtime.activeSocketCount == 0, runtime.trackedEndpointCount > 0 {
            reasons.append("no_active_sockets_with_tracked_endpoints")
            degradedSignals += 1
        }

        if runtime.eventCount > 0, runtime.totalFailures > 0 {
            reasons.append("runtime_events_present_with_failures")
            degradedSignals += 1
        }

        if let monitor {
            if monitor.running == false {
                reasons.append("monitor_not_running")
                degradedSignals += 1
            }

            if monitor.consecutiveUnhealthyChecks >= 3 {
                reasons.append("monitor_unhealthy_streak=\(monitor.consecutiveUnhealthyChecks)")
                degradedSignals += 1
            }

            if monitor.consecutiveUnhealthyChecks >= 6 {
                reasons.append("monitor_critical_unhealthy_streak=\(monitor.consecutiveUnhealthyChecks)")
                unhealthySignals += 1
            }

            if monitor.lastHealth == false {
                reasons.append("monitor_last_health_unhealthy")
                degradedSignals += 1
            }
        }

        if let selfTest {
            if selfTest.healthy == false {
                reasons.append("self_test_unhealthy")
                degradedSignals += 1
            }

            let failedChecks = selfTest.checks.filter { $0.passed == false }
            if failedChecks.isEmpty == false {
                reasons.append("self_test_failed_checks=\(failedChecks.count)")
                degradedSignals += 1
            }

            if failedChecks.contains(where: { $0.name == "ping" }) {
                reasons.append("self_test_ping_failed")
                unhealthySignals += 1
            }
        }

        if unhealthySignals > 0 {
            return RedisRuntimeGovernanceDecision(
                severity: .unhealthy,
                action: .evaluateFallbackBias,
                reasons: reasons
            )
        }

        if degradedSignals > 0 {
            return RedisRuntimeGovernanceDecision(
                severity: .degraded,
                action: .observeAndTune,
                reasons: reasons
            )
        }

        return RedisRuntimeGovernanceDecision(
            severity: .healthy,
            action: .continueNormal,
            reasons: reasons.isEmpty ? ["runtime_healthy"] : reasons
        )
    }

    static func logDecision(
        _ decision: RedisRuntimeGovernanceDecision,
        domain: RedisLimiterDomain,
        logger: Logger,
        context: String,
        additionalMetadata: Logger.Metadata = [:],
        endpoint: RedisRuntimeEndpoint? = nil
    ) {
        var metadata = decision.metadata
        for (key, value) in additionalMetadata {
            metadata[key] = value
        }
        metadata["\(domain.metadataPrefix)_redis_runtime_governance_context"] = .string(context)

        Task {
            await RedisRuntimeGovernanceTracker.shared.record(
                domain: domain,
                endpoint: endpoint,
                context: context,
                decision: decision,
                logger: logger
            )

            let trackerSnapshot = await RedisRuntimeGovernanceTracker.shared.snapshot(
                domain: domain,
                endpoint: endpoint
            )
            let domainSummary = await RedisRuntimeGovernanceTracker.shared.domainSummary(domain: domain)
            let runbookPlan = RedisRuntimeGovernanceRunbook.buildPlan(
                decision: decision,
                trackerSnapshot: trackerSnapshot,
                domainSummary: domainSummary,
                domain: domain,
                context: context
            )
            RedisRuntimeGovernanceRunbook.logPlan(
                runbookPlan,
                logger: logger,
                metadataPrefix: domain.metadataPrefix
            )
            let governanceDigest = RedisRuntimeGovernanceDigestReporter.buildDigest(
                domain: domain,
                endpoint: endpoint,
                context: context,
                trackerSnapshot: trackerSnapshot,
                domainSummary: domainSummary
            )
            await RedisRuntimeGovernanceDigestTracker.shared.recordAndLog(
                digest: governanceDigest,
                domain: domain,
                endpoint: endpoint,
                logger: logger,
                metadataPrefix: domain.metadataPrefix
            )
        }

        switch decision.severity {
        case .healthy:
            logger.notice(
                "Redis runtime governance decision",
                metadata: metadata
            )
        case .degraded:
            logger.warning(
                "Redis runtime governance decision",
                metadata: metadata
            )
        case .unhealthy:
            logger.error(
                "Redis runtime governance decision",
                metadata: metadata
            )
        }
    }

    static func monitorDecision(
        runtimeSnapshot: RedisRuntimeClient.RuntimeSnapshot,
        monitorSnapshot: RedisRuntimeHealthMonitor.Snapshot,
        domain: RedisLimiterDomain,
        logger: Logger,
        context: String,
        endpoint: RedisRuntimeEndpoint?
    ) {
        let decision = evaluate(
            .init(
                runtimeSnapshot: runtimeSnapshot,
                monitorSnapshot: monitorSnapshot,
                selfTestReport: nil
            )
        )

        logDecision(
            decision,
            domain: domain,
            logger: logger,
            context: context,
            additionalMetadata: [
                "\(domain.metadataPrefix)_redis_runtime_active_socket_count": .string(String(runtimeSnapshot.activeSocketCount)),
                "\(domain.metadataPrefix)_redis_runtime_tracked_endpoint_count": .string(String(runtimeSnapshot.trackedEndpointCount)),
                "\(domain.metadataPrefix)_redis_runtime_event_count": .string(String(runtimeSnapshot.eventCount)),
                "\(domain.metadataPrefix)_redis_monitor_unhealthy_streak": .string(String(monitorSnapshot.consecutiveUnhealthyChecks)),
                "\(domain.metadataPrefix)_redis_monitor_transition_count": .string(String(monitorSnapshot.transitionCount))
            ],
            endpoint: endpoint
        )
    }

    static func selfTestDecision(
        runtimeSnapshot: RedisRuntimeClient.RuntimeSnapshot,
        selfTestReport: RedisRuntimeSelfTestReport,
        domain: RedisLimiterDomain,
        logger: Logger,
        context: String,
        endpoint: RedisRuntimeEndpoint?
    ) {
        let decision = evaluate(
            .init(
                runtimeSnapshot: runtimeSnapshot,
                monitorSnapshot: nil,
                selfTestReport: selfTestReport
            )
        )

        logDecision(
            decision,
            domain: domain,
            logger: logger,
            context: context,
            additionalMetadata: [
                "\(domain.metadataPrefix)_redis_runtime_active_socket_count": .string(String(runtimeSnapshot.activeSocketCount)),
                "\(domain.metadataPrefix)_redis_runtime_failure_count": .string(String(runtimeSnapshot.totalFailures)),
                "\(domain.metadataPrefix)_redis_runtime_success_count": .string(String(runtimeSnapshot.totalSuccesses)),
                "\(domain.metadataPrefix)_redis_self_test_healthy": .string(selfTestReport.healthy ? "true" : "false")
            ],
            endpoint: endpoint
        )
    }
}
