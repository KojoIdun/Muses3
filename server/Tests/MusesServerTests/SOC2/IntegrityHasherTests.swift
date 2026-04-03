import Foundation
import XCTest
@testable import MusesServer

final class IntegrityHasherTests: XCTestCase {
    func testSHA256HexProducesStableLength() {
        let hash = IntegrityHasher.sha256Hex("hello")
        XCTAssertEqual(hash.count, 64)
        XCTAssertEqual(hash, IntegrityHasher.sha256Hex("hello"))
        XCTAssertNotEqual(hash, IntegrityHasher.sha256Hex("hello2"))
    }

    func testIncidentHashChangesWhenInputsChange() {
        let base = IntegrityHasher.incidentHash(
            title: "Outage",
            severity: "high",
            status: "open",
            ownerUserID: UUID(uuidString: "11111111-1111-1111-1111-111111111111"),
            details: "db errors",
            acknowledgedAt: nil,
            resolvedAt: nil
        )

        let changedStatus = IntegrityHasher.incidentHash(
            title: "Outage",
            severity: "high",
            status: "resolved",
            ownerUserID: UUID(uuidString: "11111111-1111-1111-1111-111111111111"),
            details: "db errors",
            acknowledgedAt: nil,
            resolvedAt: nil
        )

        XCTAssertNotEqual(base, changedStatus)
    }

    func testDeploymentHashChangesWhenVersionChanges() {
        let deployedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let v1 = IntegrityHasher.deploymentHash(
            version: "1.2.3",
            environment: "prod",
            actorUserID: nil,
            notes: "normal",
            deployedAt: deployedAt
        )

        let v2 = IntegrityHasher.deploymentHash(
            version: "1.2.4",
            environment: "prod",
            actorUserID: nil,
            notes: "normal",
            deployedAt: deployedAt
        )

        XCTAssertNotEqual(v1, v2)
    }

    func testDeploymentHashIgnoresCaseAndWhitespaceForEnvironment() {
        let deployedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let a = IntegrityHasher.deploymentHash(
            version: "1.2.3",
            environment: " PROD ",
            actorUserID: nil,
            notes: nil,
            deployedAt: deployedAt
        )

        let b = IntegrityHasher.deploymentHash(
            version: "1.2.3",
            environment: "prod",
            actorUserID: nil,
            notes: nil,
            deployedAt: deployedAt
        )

        XCTAssertEqual(a, b)
    }
}
