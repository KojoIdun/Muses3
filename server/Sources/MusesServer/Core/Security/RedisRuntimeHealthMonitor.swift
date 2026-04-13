import Foundation
import Vapor

actor RedisRuntimeHealthMonitor {
    struct Policy: Sendable, Equatable {
        let enabled: Bool
        let intervalSeconds: TimeInterval
        let unhealthyWarnThreshold: Int
        let startupDelaySeconds: TimeInterval
        let intervalJitterRatio: Double
        let transitionHistoryLimit: Int

        static let disabled = Policy(
            enabled: false,
            intervalSeconds: 0,
            unhealthyWarnThreshold: 0,
            startupDelaySeconds: 0,
            intervalJitterRatio: 0,
            transitionHistoryLimit: 0
        )

        static let `default` = Policy(
            enabled: true,
            intervalSeconds: 30,
            unhealthyWarnThreshold: 3,
            startupDelaySeconds: 1,
            intervalJitterRatio: 0.15,
            transitionHistoryLimit: 128
        )

        var normalized: Policy {
            guard enabled else {
                return .disabled
            }
            return Policy(
                enabled: true,
                intervalSeconds: max(5, intervalSeconds),
                unhealthyWarnThreshold: max(1, unhealthyWarnThreshold),
                startupDelaySeconds: max(0, startupDelaySeconds),
                intervalJitterRatio: min(max(intervalJitterRatio, 0), 0.50),
                transitionHistoryLimit: max(16, transitionHistoryLimit)
            )
        }
    }

    struct TransitionEvent: Sendable, Equatable {
        let monitorKey: String
        let date: Date
        let becameHealthy: Bool
        let unhealthyStreak: Int
    }

    struct Snapshot: Sendable, Equatable {
        let monitorKey: String
        let running: Bool
        let consecutiveUnhealthyChecks: Int
        let lastHealth: Bool?
        let transitionCount: Int
    }

    struct State: Sendable {
        var task: Task<Void, Never>
        var consecutiveUnhealthyChecks: Int
        var lastHealth: Bool?
        var transitions: [TransitionEvent]
        var policy: Policy
    }

    static let shared = RedisRuntimeHealthMonitor()

    private var states: [String: State] = [:]

    func start(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        runtimeClient: RedisRuntimeClient,
        logger: Logger,
        policy: Policy
    ) {
        let normalized = policy.normalized
        let monitorKey = Self.monitorKey(domain: domain, endpoint: endpoint)

        if normalized.enabled == false {
            stop(domain: domain, endpoint: endpoint)
            logger.notice(
                "Redis runtime health monitor disabled",
                metadata: [
                    "\(domain.metadataPrefix)_redis_health_monitor_enabled": .string("false"),
                    "\(domain.metadataPrefix)_redis_health_monitor_key": .string(monitorKey)
                ]
            )
            return
        }

        if let existing = states[monitorKey] {
            existing.task.cancel()
            states[monitorKey] = nil
        }

        let task = Task { [normalized] in
            await self.runLoop(
                domain: domain,
                endpoint: endpoint,
                runtimeClient: runtimeClient,
                logger: logger,
                policy: normalized,
                monitorKey: monitorKey
            )
        }

        states[monitorKey] = State(
            task: task,
            consecutiveUnhealthyChecks: 0,
            lastHealth: nil,
            transitions: [],
            policy: normalized
        )

        logger.notice(
            "Redis runtime health monitor started",
            metadata: [
                "\(domain.metadataPrefix)_redis_health_monitor_enabled": .string("true"),
                "\(domain.metadataPrefix)_redis_health_monitor_key": .string(monitorKey),
                "\(domain.metadataPrefix)_redis_health_monitor_interval_seconds": .string(String(normalized.intervalSeconds)),
                "\(domain.metadataPrefix)_redis_health_monitor_unhealthy_warn_threshold": .string(String(normalized.unhealthyWarnThreshold)),
                "\(domain.metadataPrefix)_redis_health_monitor_startup_delay_seconds": .string(String(normalized.startupDelaySeconds)),
                "\(domain.metadataPrefix)_redis_health_monitor_interval_jitter_ratio": .string(String(normalized.intervalJitterRatio)),
                "\(domain.metadataPrefix)_redis_health_monitor_transition_history_limit": .string(String(normalized.transitionHistoryLimit))
            ]
        )
    }

    func stop(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?
    ) {
        let monitorKey = Self.monitorKey(domain: domain, endpoint: endpoint)
        if let existing = states[monitorKey] {
            existing.task.cancel()
            states[monitorKey] = nil
        }
    }

    func snapshot(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?
    ) -> Snapshot {
        let monitorKey = Self.monitorKey(domain: domain, endpoint: endpoint)
        guard let state = states[monitorKey] else {
            return Snapshot(
                monitorKey: monitorKey,
                running: false,
                consecutiveUnhealthyChecks: 0,
                lastHealth: nil,
                transitionCount: 0
            )
        }
        return Snapshot(
            monitorKey: monitorKey,
            running: true,
            consecutiveUnhealthyChecks: state.consecutiveUnhealthyChecks,
            lastHealth: state.lastHealth,
            transitionCount: state.transitions.count
        )
    }

    func recentTransitions(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        limit: Int = 20
    ) -> [TransitionEvent] {
        let monitorKey = Self.monitorKey(domain: domain, endpoint: endpoint)
        guard let state = states[monitorKey] else {
            return []
        }
        let bounded = max(1, min(limit, state.policy.transitionHistoryLimit))
        return Array(state.transitions.suffix(bounded))
    }

    private func runLoop(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        runtimeClient: RedisRuntimeClient,
        logger: Logger,
        policy: Policy,
        monitorKey: String
    ) async {
        if policy.startupDelaySeconds > 0 {
            let startupDelayNanoseconds = UInt64((policy.startupDelaySeconds * 1_000_000_000).rounded())
            do {
                try await Task.sleep(nanoseconds: startupDelayNanoseconds)
            } catch {
                return
            }
        }

        while Task.isCancelled == false {
            let report = await RedisRuntimeSelfTestRunner.run(
                domain: domain,
                runtimeClient: runtimeClient,
                endpoint: endpoint,
                logger: logger
            )

            await updateState(
                domain: domain,
                monitorKey: monitorKey,
                report: report,
                policy: policy,
                logger: logger
            )

            let runtimeSnapshot = await runtimeClient.runtimeSnapshot()
            let monitorSnapshot = await snapshot(domain: domain, endpoint: endpoint)
            RedisRuntimeGovernancePolicy.monitorDecision(
                runtimeSnapshot: runtimeSnapshot,
                monitorSnapshot: monitorSnapshot,
                domain: domain,
                logger: logger,
                context: "background_monitor",
                endpoint: endpoint
            )

            let jitterRatio = policy.intervalJitterRatio
            let randomScale: Double
            if jitterRatio > 0 {
                randomScale = Double.random(in: (1 - jitterRatio)...(1 + jitterRatio))
            } else {
                randomScale = 1
            }
            let jitteredInterval = max(1, policy.intervalSeconds * randomScale)
            let delayNanoseconds = UInt64((jitteredInterval * 1_000_000_000).rounded())
            do {
                try await Task.sleep(nanoseconds: delayNanoseconds)
            } catch {
                break
            }
        }
    }

    private func updateState(
        domain: RedisLimiterDomain,
        monitorKey: String,
        report: RedisRuntimeSelfTestReport?,
        policy: Policy,
        logger: Logger
    ) {
        guard var state = states[monitorKey] else {
            return
        }

        let healthy = report?.healthy ?? false
        let previous = state.lastHealth

        if healthy {
            state.consecutiveUnhealthyChecks = 0
        } else {
            state.consecutiveUnhealthyChecks += 1
        }
        state.lastHealth = healthy
        states[monitorKey] = state

        if previous != healthy {
            let transitionEvent = TransitionEvent(
                monitorKey: monitorKey,
                date: Date(),
                becameHealthy: healthy,
                unhealthyStreak: state.consecutiveUnhealthyChecks
            )
            state.transitions.append(transitionEvent)
            let maxTransitions = max(1, policy.transitionHistoryLimit)
            if state.transitions.count > maxTransitions {
                state.transitions = Array(state.transitions.suffix(maxTransitions))
            }
            states[monitorKey] = state

            logger.log(
                level: healthy ? .notice : .warning,
                "Redis runtime health monitor state changed",
                metadata: [
                    "\(domain.metadataPrefix)_redis_health_monitor_key": .string(monitorKey),
                    "\(domain.metadataPrefix)_redis_health_monitor_previous_healthy": .string(previous.map { $0 ? "true" : "false" } ?? "unknown"),
                    "\(domain.metadataPrefix)_redis_health_monitor_current_healthy": .string(healthy ? "true" : "false"),
                    "\(domain.metadataPrefix)_redis_health_monitor_unhealthy_streak": .string(String(state.consecutiveUnhealthyChecks))
                ]
            )
        }

        if healthy == false, state.consecutiveUnhealthyChecks >= policy.unhealthyWarnThreshold {
            logger.warning(
                "Redis runtime health monitor unhealthy threshold reached",
                metadata: [
                    "\(domain.metadataPrefix)_redis_health_monitor_key": .string(monitorKey),
                    "\(domain.metadataPrefix)_redis_health_monitor_unhealthy_streak": .string(String(state.consecutiveUnhealthyChecks)),
                    "\(domain.metadataPrefix)_redis_health_monitor_threshold": .string(String(policy.unhealthyWarnThreshold))
                ]
            )
        }

    }

    static func monitorKey(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?
    ) -> String {
        guard let endpoint else {
            return "\(domain.rawValue):missing"
        }
        return "\(domain.rawValue):\(endpoint.host):\(endpoint.port):db\(endpoint.database)"
    }
}
