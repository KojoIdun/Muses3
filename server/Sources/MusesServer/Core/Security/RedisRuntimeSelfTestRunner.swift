import Foundation
import Vapor

struct RedisRuntimeSelfTestReport: Sendable, Equatable {
    struct Check: Sendable, Equatable {
        let name: String
        let passed: Bool
        let detail: String
    }

    let domain: RedisLimiterDomain
    let endpointHost: String
    let endpointPort: Int
    let healthy: Bool
    let checks: [Check]
    let evaluatedAt: Date

    var metadata: Logger.Metadata {
        var metadata: Logger.Metadata = [
            "\(domain.metadataPrefix)_redis_self_test_host": .string(endpointHost),
            "\(domain.metadataPrefix)_redis_self_test_port": .string(String(endpointPort)),
            "\(domain.metadataPrefix)_redis_self_test_healthy": .string(healthy ? "true" : "false"),
            "\(domain.metadataPrefix)_redis_self_test_check_count": .string(String(checks.count)),
            "\(domain.metadataPrefix)_redis_self_test_evaluated_at": .string(String(Int(evaluatedAt.timeIntervalSince1970)))
        ]

        let failures = checks.filter { $0.passed == false }
        metadata["\(domain.metadataPrefix)_redis_self_test_failure_count"] = .string(String(failures.count))
        metadata["\(domain.metadataPrefix)_redis_self_test_failures"] = .array(
            failures.map { .string("\($0.name):\($0.detail)") }
        )

        metadata["\(domain.metadataPrefix)_redis_self_test_checks"] = .array(
            checks.map { check in
                .string("\(check.name)=\(check.passed ? "pass" : "fail"):\(check.detail)")
            }
        )
        return metadata
    }
}

enum RedisRuntimeSelfTestRunner {
    static func run(
        domain: RedisLimiterDomain,
        runtimeClient: RedisRuntimeClient,
        endpoint: RedisRuntimeEndpoint?,
        logger: Logger
    ) async -> RedisRuntimeSelfTestReport? {
        guard let endpoint else {
            logger.warning(
                "Redis self-test skipped: missing endpoint",
                metadata: [
                    "\(domain.metadataPrefix)_redis_self_test_skipped": .string("true"),
                    "\(domain.metadataPrefix)_redis_self_test_reason": .string("missing_endpoint")
                ]
            )
            return nil
        }

        let report = await evaluate(
            domain: domain,
            runtimeClient: runtimeClient,
            endpoint: endpoint
        )

        logger.log(
            level: report.healthy ? .notice : .warning,
            "Redis runtime self-test completed",
            metadata: report.metadata
        )

        let runtimeSnapshot = await runtimeClient.runtimeSnapshot()
        RedisRuntimeGovernancePolicy.selfTestDecision(
            runtimeSnapshot: runtimeSnapshot,
            selfTestReport: report,
            domain: domain,
            logger: logger,
            context: "startup_self_test",
            endpoint: endpoint
        )

        return report
    }

    private static func evaluate(
        domain: RedisLimiterDomain,
        runtimeClient: RedisRuntimeClient,
        endpoint: RedisRuntimeEndpoint
    ) async -> RedisRuntimeSelfTestReport {
        var checks: [RedisRuntimeSelfTestReport.Check] = []

        let pingCheck = await evaluatePing(
            runtimeClient: runtimeClient,
            endpoint: endpoint
        )
        checks.append(pingCheck)

        let snapshotCheck = await evaluateSnapshot(runtimeClient: runtimeClient)
        checks.append(snapshotCheck)

        let eventQueryCheck = await evaluateEventQuery(runtimeClient: runtimeClient)
        checks.append(eventQueryCheck)

        let healthy = checks.allSatisfy { $0.passed }
        return RedisRuntimeSelfTestReport(
            domain: domain,
            endpointHost: endpoint.host,
            endpointPort: endpoint.port,
            healthy: healthy,
            checks: checks,
            evaluatedAt: Date()
        )
    }

    private static func evaluatePing(
        runtimeClient: RedisRuntimeClient,
        endpoint: RedisRuntimeEndpoint
    ) async -> RedisRuntimeSelfTestReport.Check {
        do {
            let ping = try await runtimeClient.ping(endpoint: endpoint)
            return RedisRuntimeSelfTestReport.Check(
                name: "ping",
                passed: ping,
                detail: ping ? "pong" : "unexpected_response"
            )
        } catch {
            return RedisRuntimeSelfTestReport.Check(
                name: "ping",
                passed: false,
                detail: String(describing: error)
            )
        }
    }

    private static func evaluateSnapshot(
        runtimeClient: RedisRuntimeClient
    ) async -> RedisRuntimeSelfTestReport.Check {
        let snapshot = await runtimeClient.runtimeSnapshot()
        let passed = snapshot.activeSocketCount >= 0
            && snapshot.trackedEndpointCount >= 0
            && snapshot.eventCount >= 0

        return RedisRuntimeSelfTestReport.Check(
            name: "runtime_snapshot",
            passed: passed,
            detail: "active=\(snapshot.activeSocketCount),tracked=\(snapshot.trackedEndpointCount),events=\(snapshot.eventCount)"
        )
    }

    private static func evaluateEventQuery(
        runtimeClient: RedisRuntimeClient
    ) async -> RedisRuntimeSelfTestReport.Check {
        let events = await runtimeClient.queryEvents(
            .init(
                limit: 5,
                kind: nil,
                endpointHost: nil,
                endpointPort: nil
            )
        )

        return RedisRuntimeSelfTestReport.Check(
            name: "event_query",
            passed: events.count <= 5,
            detail: "returned=\(events.count)"
        )
    }
}
