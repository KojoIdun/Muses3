import XCTest
@testable import MusesServer

final class ObservabilityServiceFallbackPolicyTests: XCTestCase {
    func testAllowsNoOpFallbackInTestingAndDevelopment() {
        XCTAssertTrue(ObservabilityFallbackPolicy.allowsNoOpObservabilityFallback(environmentName: "testing", overrideValue: nil))
        XCTAssertTrue(ObservabilityFallbackPolicy.allowsNoOpObservabilityFallback(environmentName: "development", overrideValue: nil))
        XCTAssertTrue(ObservabilityFallbackPolicy.allowsNoOpObservabilityFallback(environmentName: "dev", overrideValue: nil))
    }

    func testRequiresExplicitOverrideOutsideDevAndTest() {
        XCTAssertFalse(ObservabilityFallbackPolicy.allowsNoOpObservabilityFallback(environmentName: "production", overrideValue: nil))
        XCTAssertFalse(ObservabilityFallbackPolicy.allowsNoOpObservabilityFallback(environmentName: "staging", overrideValue: "0"))
        XCTAssertTrue(ObservabilityFallbackPolicy.allowsNoOpObservabilityFallback(environmentName: "production", overrideValue: "1"))
    }

    func testAcceptsTruthyOverrideAliasesWithWhitespaceAndCaseInsensitivity() {
        XCTAssertTrue(ObservabilityFallbackPolicy.overrideValueIsTruthy("true"))
        XCTAssertTrue(ObservabilityFallbackPolicy.overrideValueIsTruthy(" YES "))
        XCTAssertTrue(ObservabilityFallbackPolicy.overrideValueIsTruthy("On"))
        XCTAssertTrue(ObservabilityFallbackPolicy.overrideValueIsTruthy(" 1 "))
        XCTAssertFalse(ObservabilityFallbackPolicy.overrideValueIsTruthy("enabled"))
    }
}
