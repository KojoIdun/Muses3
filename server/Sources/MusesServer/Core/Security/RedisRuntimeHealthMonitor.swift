import Foundation
import Vapor

actor RedisRuntimeHealthMonitor {
    struct Policy: Sendable, Equatable {
        let enabled: Bool
        let intervalSeconds: TimeInterval
        let unhealthyWarnThreshold: Int

        static let disabled = Policy(
            enabled: false,
            intervalSeconds: 0,
            unhealthyWarnThreshold: 0
        )

        static let `default` = Policy(
            enabled: true,
            intervalSeconds: 30,
            unhealthyWarnThreshold: 3
        )

        var normalized: Policy {
            guard enabled else {
                return .disabled
            }
            return Policy(
                enabled: true,
                intervalSeconds: max(5, intervalSeconds),
                unhealthyWarnThreshold: max(1, unhealthyWarnThreshold)
            )
        }
    }

    struct State: Sendable {
        var task: Task<Void, Never>
        var consecutiveUnhealthyChecks: Int
        var lastHealth: Bool?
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
            lastHealth: nil
        )

        logger.notice(
            "Redis runtime health monitor started",
            metadata: [
                "\(domain.metadataPrefix)_redis_health_monitor_enabled": .string("true"),
                "\(domain.metadataPrefix)_redis_health_monitor_key": .string(monitorKey),
                "\(domain.metadataPrefix)_redis_health_monitor_interval_seconds": .string(String(normalized.intervalSeconds)),
                "\(domain.metadataPrefix)_redis_health_monitor_unhealthy_warn_threshold": .string(String(normalized.unhealthyWarnThreshold))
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

    private func runLoop(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        runtimeClient: RedisRuntimeClient,
        logger: Logger,
        policy: Policy,
        monitorKey: String
    ) async {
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

            let delayNanoseconds = UInt64((policy.intervalSeconds * 1_000_000_000).rounded())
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
