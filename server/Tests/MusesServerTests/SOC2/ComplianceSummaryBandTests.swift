import XCTest
@testable import MusesServer

final class ComplianceSummaryBandTests: XCTestCase {
    func testExcellentBand() {
        let checks = makeChecks(pass: 10, warn: 0, fail: 0)
        let summary = ComplianceMonitorService.makeSummary(from: checks)
        XCTAssertEqual(summary.scorePercent, 100)
        XCTAssertEqual(summary.scoreBand, "excellent")
    }

    func testGoodBand() {
        let checks = makeChecks(pass: 8, warn: 1, fail: 1)
        let summary = ComplianceMonitorService.makeSummary(from: checks)
        XCTAssertEqual(summary.scorePercent, 80)
        XCTAssertEqual(summary.scoreBand, "good")
    }

    func testNeedsImprovementBand() {
        let checks = makeChecks(pass: 7, warn: 1, fail: 2)
        let summary = ComplianceMonitorService.makeSummary(from: checks)
        XCTAssertEqual(summary.scorePercent, 70)
        XCTAssertEqual(summary.scoreBand, "needs_improvement")
    }

    func testHighRiskBand() {
        let checks = makeChecks(pass: 2, warn: 2, fail: 6)
        let summary = ComplianceMonitorService.makeSummary(from: checks)
        XCTAssertEqual(summary.scorePercent, 20)
        XCTAssertEqual(summary.scoreBand, "high_risk")
    }

    func testEmptySetDefaultsToHighRiskAndZeroScore() {
        let summary = ComplianceMonitorService.makeSummary(from: [])
        XCTAssertEqual(summary.totalChecks, 0)
        XCTAssertEqual(summary.scorePercent, 0)
        XCTAssertEqual(summary.scoreBand, "high_risk")
    }

    private func makeChecks(pass: Int, warn: Int, fail: Int) -> [ComplianceCheckResultDTO] {
        var checks: [ComplianceCheckResultDTO] = []

        for index in 0..<pass {
            checks.append(.init(key: "pass_\(index)", status: "pass", details: ""))
        }

        for index in 0..<warn {
            checks.append(.init(key: "warn_\(index)", status: "warn", details: ""))
        }

        for index in 0..<fail {
            checks.append(.init(key: "fail_\(index)", status: "fail", details: ""))
        }

        return checks
    }
}
