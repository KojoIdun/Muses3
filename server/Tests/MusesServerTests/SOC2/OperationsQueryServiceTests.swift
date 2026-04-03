import XCTest
@testable import MusesServer

final class OperationsQueryServiceTests: XCTestCase {
    func testNormalizePaginationDefaults() {
        let pagination = OperationsQueryService.normalizePagination(page: nil, perPage: nil)
        XCTAssertEqual(pagination.page, 1)
        XCTAssertEqual(pagination.perPage, 25)
        XCTAssertEqual(pagination.offset, 0)
    }

    func testNormalizePaginationBounds() {
        let low = OperationsQueryService.normalizePagination(page: 0, perPage: 0)
        XCTAssertEqual(low.page, 1)
        XCTAssertEqual(low.perPage, 1)

        let high = OperationsQueryService.normalizePagination(page: 2, perPage: 500)
        XCTAssertEqual(high.page, 2)
        XCTAssertEqual(high.perPage, 100)
        XCTAssertEqual(high.offset, 100)
    }

    func testNormalizeOptionalToken() {
        XCTAssertNil(OperationsQueryService.normalizeOptionalToken(nil))
        XCTAssertNil(OperationsQueryService.normalizeOptionalToken("   "))
        XCTAssertEqual(OperationsQueryService.normalizeOptionalToken("  OPEN  "), "open")
    }

    func testRequireIncidentStatus() throws {
        XCTAssertNil(try OperationsQueryService.requireIncidentStatus(nil))
        XCTAssertEqual(try OperationsQueryService.requireIncidentStatus(" OPEN "), "open")
        XCTAssertThrowsError(try OperationsQueryService.requireIncidentStatus("pending"))
    }

    func testRequireIncidentSeverity() throws {
        XCTAssertNil(try OperationsQueryService.requireIncidentSeverity(nil))
        XCTAssertEqual(try OperationsQueryService.requireIncidentSeverity(" CRITICAL "), "critical")
        XCTAssertThrowsError(try OperationsQueryService.requireIncidentSeverity("urgent"))
    }

    func testAllowedSetsRemainStable() {
        XCTAssertTrue(OperationsQueryService.allowedIncidentSeverities.contains("low"))
        XCTAssertTrue(OperationsQueryService.allowedIncidentSeverities.contains("critical"))
        XCTAssertTrue(OperationsQueryService.allowedIncidentStatuses.contains("open"))
        XCTAssertTrue(OperationsQueryService.allowedIncidentStatuses.contains("resolved"))
    }
}
