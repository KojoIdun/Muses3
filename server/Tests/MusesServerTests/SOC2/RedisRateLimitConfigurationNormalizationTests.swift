import XCTest
@testable import MusesServer

final class RedisRateLimitConfigurationNormalizationTests: XCTestCase {
    func testAuthDigestAuditSnapshotIntervalAllowsExplicitZero() {
        let configuration = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditSnapshotIntervalEvents: "0"
        )

        XCTAssertNotNil(configuration)
        XCTAssertEqual(configuration?.governanceDigestAuditSnapshotIntervalEvents, 0)
    }

    func testAuthDigestAuditSnapshotIntervalFallsBackWhenNegative() {
        let configuration = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditSnapshotIntervalEvents: "-1"
        )

        XCTAssertNotNil(configuration)
        XCTAssertEqual(
            configuration?.governanceDigestAuditSnapshotIntervalEvents,
            AuthRateLimitRedisConfiguration.defaultGovernanceDigestAuditSnapshotIntervalEvents
        )
    }

    func testAuthDigestAuditTrendWindowRemainsPositiveOnly() {
        let configuration = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditTrendWindowSize: "0"
        )

        XCTAssertNotNil(configuration)
        XCTAssertEqual(
            configuration?.governanceDigestAuditTrendWindowSize,
            AuthRateLimitRedisConfiguration.defaultGovernanceDigestAuditTrendWindowSize
        )
    }

    func testAuthDigestAuditCriticalOnlyParsesEnabledAliases() {
        let configuration = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditCriticalOnly: "enabled"
        )

        XCTAssertNotNil(configuration)
        XCTAssertTrue(configuration?.governanceDigestAuditCriticalOnly == true)
    }

    func testGlobalDigestAuditSnapshotIntervalAllowsExplicitZero() {
        let configuration = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditSnapshotIntervalEvents: "0"
        )

        XCTAssertNotNil(configuration)
        XCTAssertEqual(configuration?.governanceDigestAuditSnapshotIntervalEvents, 0)
    }

    func testGlobalDigestAuditSnapshotIntervalFallsBackWhenInvalid() {
        let configuration = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditSnapshotIntervalEvents: "not-a-number"
        )

        XCTAssertNotNil(configuration)
        XCTAssertEqual(
            configuration?.governanceDigestAuditSnapshotIntervalEvents,
            GlobalRateLimitRedisConfiguration.defaultGovernanceDigestAuditSnapshotIntervalEvents
        )
    }

    func testGlobalDigestAuditTrendWindowRemainsPositiveOnly() {
        let configuration = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditTrendWindowSize: "-2"
        )

        XCTAssertNotNil(configuration)
        XCTAssertEqual(
            configuration?.governanceDigestAuditTrendWindowSize,
            GlobalRateLimitRedisConfiguration.defaultGovernanceDigestAuditTrendWindowSize
        )
    }

    func testGlobalRedisURLMustBeNonEmptyAfterTrim() {
        let configuration = GlobalRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "    "
        )

        XCTAssertNil(configuration)
    }

    func testAuthSnapshotIntervalZeroCreatesExpectedAuditPolicy() {
        let configuration = AuthRateLimitRedisConfiguration.fromEnvironment(
            redisURL: "redis://localhost:6379/0",
            governanceDigestAuditSnapshotIntervalEvents: "0",
            governanceDigestAuditTrendWindowSize: "33"
        )
        XCTAssertNotNil(configuration)

        let policy = RedisRuntimeGovernanceDigestAuditTrail.Policy(
            enabled: configuration?.governanceDigestAuditEnabled ?? false,
            historyLimit: configuration?.governanceDigestAuditHistoryLimit ?? 0,
            criticalOnly: configuration?.governanceDigestAuditCriticalOnly ?? false,
            snapshotIntervalEvents: configuration?.governanceDigestAuditSnapshotIntervalEvents ?? -1,
            trendWindowSize: configuration?.governanceDigestAuditTrendWindowSize ?? 0
        ).normalized

        XCTAssertTrue(policy.enabled)
        XCTAssertEqual(policy.snapshotIntervalEvents, 0)
        XCTAssertEqual(policy.trendWindowSize, 33)
    }

    func testGlobalSnapshotIntervalMinimumClampOnlyAppliesWhenEnabled() {
        let disabledSnapshotsPolicy = RedisRuntimeGovernanceDigestAuditTrail.Policy(
            enabled: true,
            historyLimit: 100,
            criticalOnly: false,
            snapshotIntervalEvents: 0,
            trendWindowSize: 20
        ).normalized
        XCTAssertEqual(disabledSnapshotsPolicy.snapshotIntervalEvents, 0)

        let enabledSnapshotsPolicy = RedisRuntimeGovernanceDigestAuditTrail.Policy(
            enabled: true,
            historyLimit: 100,
            criticalOnly: false,
            snapshotIntervalEvents: 1,
            trendWindowSize: 20
        ).normalized
        XCTAssertEqual(enabledSnapshotsPolicy.snapshotIntervalEvents, 5)
    }

    func testDiagnosticsAdvisoryIncludesSnapshotDisabledWhenIntervalIsZero() {
        let snapshot = RedisRuntimeConfigurationSnapshot(
            domain: .auth,
            backend: "redis",
            backendEffective: "redis_socket_adapter",
            redisURL: "redis://localhost:6379/0",
            keyPrefix: "muses:auth",
            connectTimeoutSeconds: 2,
            readTimeoutSeconds: 2,
            writeTimeoutSeconds: 2,
            failureThreshold: 3,
            failureCooldownSeconds: 5,
            idleSocketTTLSeconds: 120,
            healthRetentionTTLSeconds: 600,
            maxTrackedEndpoints: 5_000,
            eventHistoryLimit: 256,
            healthMonitorEnabled: true,
            healthMonitorIntervalSeconds: 30,
            healthMonitorUnhealthyWarnThreshold: 3,
            healthMonitorStartupDelaySeconds: 1,
            healthMonitorIntervalJitterRatio: 0.15,
            healthMonitorTransitionHistoryLimit: 128,
            governanceTrackerEnabled: true,
            governanceDecisionHistoryLimit: 128,
            governanceDegradedEscalationThreshold: 4,
            governanceUnhealthyEscalationThreshold: 1,
            governanceEscalationCooldownSeconds: 30,
            governanceSummaryLogIntervalSeconds: 120,
            governanceTransitionHistoryLimit: 128,
            governanceDomainSummaryLogIntervalSeconds: 180,
            governanceStaleStateTTLSeconds: 1_800,
            governanceDigestTrackerEnabled: true,
            governanceDigestTrackerHistoryLimit: 128,
            governanceDigestTrackerScoreDeltaThreshold: 15,
            governanceDigestTrackerDomainSummaryIntervalEvents: 20,
            governanceDigestTrackerDomainSummaryHistoryLimit: 64,
            governanceDigestAuditEnabled: true,
            governanceDigestAuditHistoryLimit: 256,
            governanceDigestAuditCriticalOnly: false,
            governanceDigestAuditSnapshotIntervalEvents: 0,
            governanceDigestAuditTrendWindowSize: 20
        )

        let advisories = RedisRuntimeDiagnosticsMetadata.advisoryMessages(snapshot)
        XCTAssertTrue(advisories.contains("governance_digest_audit_snapshot_disabled"))
    }
}
