import XCTVapor
@testable import MusesServer

final class PermissionMiddlewareTests: XCTestCase {
    override func tearDown() {
        unsetenv("RBAC_ENFORCEMENT_MODE")
    }

    func testEnforceModeRejectsUnauthenticatedRequest() async throws {
        setenv("RBAC_ENFORCEMENT_MODE", "enforce", 1)
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(PermissionMiddleware(requiredPermission: "incident.manage"))
        app.get("secure") { _ in "ok" }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

    func testAuditModeAllowsUnauthenticatedRequest() async throws {
        setenv("RBAC_ENFORCEMENT_MODE", "audit", 1)
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(PermissionMiddleware(requiredPermission: "incident.manage"))
        app.get("secure") { _ in "ok" }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .ok)
        }
    }
}
