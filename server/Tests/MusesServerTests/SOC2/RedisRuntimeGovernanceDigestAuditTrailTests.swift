import XCTest
import Vapor
@testable import MusesServer

final class RedisRuntimeGovernanceDigestAuditTrailTests: XCTestCase {
    private func digest(
        domain: RedisLimiterDomain = .auth,
        key: String = "auth:localhost:6379:0",
        context: String = "unit_test",
        riskScore: Int,
        unhealthyEndpoints: Int = 0,
        escalateRecommended: Int = 0
    ) -> RedisRuntimeGovernanceDigest {
        RedisRuntimeGovernanceDigest(
            domain: domain,
            monitorKey: key,
            context: context,
            severity: nil,
            decisionCount: 10,
            transitionCount: 1,
            consecutiveDegradedCount: 0,
            consecutiveUnhealthyCount: 0,
            domainTrackedEndpointCount: 1,
            domainUnhealthyEndpointCount: unhealthyEndpoints,
            domainEscalateRecommendedCount: escalateRecommended,
            riskScore: riskScore
        )
    }

    func testPolicyNormalizationKeepsZeroSnapshotIntervalDisabled() {
        let normalized = RedisRuntimeGovernanceDigestAuditTrail.Policy(
            enabled: true,
            historyLimit: 4,
            criticalOnly: false,
            snapshotIntervalEvents: 0,
            trendWindowSize: 2
        ).normalized

        XCTAssertEqual(normalized.historyLimit, 32)
        XCTAssertEqual(normalized.snapshotIntervalEvents, 0)
        XCTAssertEqual(normalized.trendWindowSize, 5)
    }

    func testPolicyNormalizationClampsPositiveSnapshotIntervalToMinimum() {
        let normalized = RedisRuntimeGovernanceDigestAuditTrail.Policy(
            enabled: true,
            historyLimit: 128,
            criticalOnly: false,
            snapshotIntervalEvents: 1,
            trendWindowSize: 20
        ).normalized

        XCTAssertEqual(normalized.snapshotIntervalEvents, 5)
    }

    func testRecordHonorsHistoryLimitAndTotalRecordedCounter() async {
        let trail = RedisRuntimeGovernanceDigestAuditTrail()
        let logger = Logger(label: "redis.audit.trail.tests.history")

        await trail.configure(
            domain: .auth,
            policy: .init(
                enabled: true,
                historyLimit: 3,
                criticalOnly: false,
                snapshotIntervalEvents: 0,
                trendWindowSize: 10
            ),
            logger: logger
        )

        for index in 0..<8 {
            await trail.record(
                digest: digest(riskScore: 10 + (index * 5)),
                significantChange: index % 2 == 0,
                logger: logger,
                metadataPrefix: "auth_rate_limit"
            )
        }

        let snapshot = await trail.snapshot(domain: .auth)
        let entries = await trail.recentEntries(domain: .auth, limit: 20)
        let totalRecorded = await trail.totalRecorded(domain: .auth)

        XCTAssertEqual(snapshot.totalEntries, 32) // configured 3 clamps to minimum 32
        XCTAssertEqual(entries.count, 8)
        XCTAssertEqual(totalRecorded, 8)
    }

    func testRecordSkipsNonCriticalDigestsWhenCriticalOnlyEnabled() async {
        let trail = RedisRuntimeGovernanceDigestAuditTrail()
        let logger = Logger(label: "redis.audit.trail.tests.critical")

        await trail.configure(
            domain: .auth,
            policy: .init(
                enabled: true,
                historyLimit: 128,
                criticalOnly: true,
                snapshotIntervalEvents: 0,
                trendWindowSize: 20
            ),
            logger: logger
        )

        await trail.record(
            digest: digest(riskScore: 35), // medium
            significantChange: true,
            logger: logger,
            metadataPrefix: "auth_rate_limit"
        )

        await trail.record(
            digest: digest(riskScore: 85), // critical
            significantChange: true,
            logger: logger,
            metadataPrefix: "auth_rate_limit"
        )

        let snapshot = await trail.snapshot(domain: .auth)
        XCTAssertEqual(snapshot.totalEntries, 1)
        XCTAssertEqual(snapshot.criticalEntries, 1)
        XCTAssertEqual(snapshot.mediumEntries, 0)
    }

    func testDomainRiskTrendReturnsEmptyWhenNoEntries() async {
        let trail = RedisRuntimeGovernanceDigestAuditTrail()
        let trend = await trail.domainRiskTrend(domain: .global, window: 10)
        XCTAssertTrue(trend.isEmpty)
    }

    func testTrendSnapshotComputesDirectionAndRates() async {
        let trail = RedisRuntimeGovernanceDigestAuditTrail()
        let logger = Logger(label: "redis.audit.trail.tests.trend")

        await trail.configure(
            domain: .global,
            policy: .init(
                enabled: true,
                historyLimit: 256,
                criticalOnly: false,
                snapshotIntervalEvents: 0,
                trendWindowSize: 6
            ),
            logger: logger
        )

        let riskSeries = [5, 10, 20, 40, 70, 90]
        for (index, riskScore) in riskSeries.enumerated() {
            await trail.record(
                digest: digest(domain: .global, key: "global:key", riskScore: riskScore),
                significantChange: index >= 3,
                logger: logger,
                metadataPrefix: "global_rate_limit"
            )
        }

        let trend = await trail.trendSnapshot(domain: .global, window: 6)
        XCTAssertEqual(trend.windowSize, 6)
        XCTAssertEqual(trend.minRiskScore, 5)
        XCTAssertEqual(trend.maxRiskScore, 90)
        XCTAssertEqual(trend.trendDirection, "deteriorating")
        XCTAssertGreaterThan(trend.criticalRate, 0)
        XCTAssertGreaterThan(trend.significantChangeRate, 0)
    }

    func testRecentEntriesRespectsLimit() async {
        let trail = RedisRuntimeGovernanceDigestAuditTrail()
        let logger = Logger(label: "redis.audit.trail.tests.recent")

        await trail.configure(
            domain: .auth,
            policy: .init(
                enabled: true,
                historyLimit: 128,
                criticalOnly: false,
                snapshotIntervalEvents: 0,
                trendWindowSize: 20
            ),
            logger: logger
        )

        for risk in [10, 20, 30, 40, 50, 60] {
            await trail.record(
                digest: digest(riskScore: risk),
                significantChange: false,
                logger: logger,
                metadataPrefix: "auth_rate_limit"
            )
        }

        let recent = await trail.recentEntries(domain: .auth, limit: 3)
        XCTAssertEqual(recent.count, 3)
        XCTAssertEqual(recent.map(\.riskScore), [40, 50, 60])
    }

    func testDisablePolicyClearsEntriesAndCounters() async {
        let trail = RedisRuntimeGovernanceDigestAuditTrail()
        let logger = Logger(label: "redis.audit.trail.tests.disable")

        await trail.configure(
            domain: .auth,
            policy: .init(
                enabled: true,
                historyLimit: 128,
                criticalOnly: false,
                snapshotIntervalEvents: 0,
                trendWindowSize: 20
            ),
            logger: logger
        )
        await trail.record(
            digest: digest(riskScore: 95),
            significantChange: true,
            logger: logger,
            metadataPrefix: "auth_rate_limit"
        )

        await trail.configure(
            domain: .auth,
            policy: .disabled,
            logger: logger
        )

        let snapshot = await trail.snapshot(domain: .auth)
        let totalRecorded = await trail.totalRecorded(domain: .auth)
        XCTAssertEqual(snapshot.totalEntries, 0)
        XCTAssertEqual(totalRecorded, 0)
    }
}
