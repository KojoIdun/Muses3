import Foundation
import XCTest
@testable import MusesServer

final class ComplianceMonitorServiceTests: XCTestCase {
    func testEncryptionKeyConfigurationValidation() {
        XCTAssertFalse(ComplianceMonitorService.isEncryptionKeyConfigured(nil))
        XCTAssertFalse(ComplianceMonitorService.isEncryptionKeyConfigured("abc"))
        XCTAssertFalse(ComplianceMonitorService.isEncryptionKeyConfigured(Data(repeating: 0x01, count: 16).base64EncodedString()))
        XCTAssertTrue(ComplianceMonitorService.isEncryptionKeyConfigured(Data(repeating: 0x01, count: 32).base64EncodedString()))
    }

    func testRetentionSchedulerEnabledParsing() {
        XCTAssertTrue(ComplianceMonitorService.isRetentionSchedulerEnabled(nil))
        XCTAssertTrue(ComplianceMonitorService.isRetentionSchedulerEnabled("true"))
        XCTAssertFalse(ComplianceMonitorService.isRetentionSchedulerEnabled("false"))
        XCTAssertFalse(ComplianceMonitorService.isRetentionSchedulerEnabled("0"))
        XCTAssertFalse(ComplianceMonitorService.isRetentionSchedulerEnabled("off"))
    }

    func testSummaryScoreBandClassification() {
        let checks: [ComplianceCheckResultDTO] = [
            .init(key: "a", status: "pass", details: ""),
            .init(key: "b", status: "pass", details: ""),
            .init(key: "c", status: "warn", details: ""),
            .init(key: "d", status: "fail", details: "")
        ]

        let summary = ComplianceMonitorService.makeSummary(from: checks)
        XCTAssertEqual(summary.totalChecks, 4)
        XCTAssertEqual(summary.passCount, 2)
        XCTAssertEqual(summary.warnCount, 1)
        XCTAssertEqual(summary.failCount, 1)
        XCTAssertEqual(summary.scorePercent, 50)
        XCTAssertEqual(summary.scoreBand, "high_risk")
    }
}
