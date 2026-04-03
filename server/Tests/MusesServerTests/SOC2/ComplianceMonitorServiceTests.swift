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
}
