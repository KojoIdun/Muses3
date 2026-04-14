import XCTest
@testable import MusesServer

final class AuthRateLimitMiddlewareDiagnosticsSnapshotTests: XCTestCase {
    override func tearDown() {
        unsetenv("AUTH_RATE_LIMIT_POLICIES")
        unsetenv("AUTH_RATE_LIMIT_EXEMPT_PATHS")
        unsetenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS")
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS")
        unsetenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS")
        super.tearDown()
    }

    func testRuntimeDiagnosticsSnapshotCapturesPolicyAndExemptCounts() {
        setenv(
            "AUTH_RATE_LIMIT_POLICIES",
            "POST:/auth/login=5/60,GET:/auth/login=2/60,/auth/register=8/60,/auth/*=20/120,POST:/auth/login=7/60,broken-entry",
            1
        )
        setenv(
            "AUTH_RATE_LIMIT_EXEMPT_PATHS",
            "/auth/health,/auth/public/*, ,/auth/public/*",
            1
        )

        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 10,
            windowSeconds: 60
        )

        let snapshot = middleware.runtimeDiagnosticsSnapshot()
        XCTAssertEqual(snapshot.defaultMaxRequests, 10)
        XCTAssertEqual(snapshot.defaultWindowSeconds, 60)
        XCTAssertEqual(snapshot.configuredPolicyCount, 6)
        XCTAssertEqual(snapshot.parsedPolicyCount, 4)
        XCTAssertEqual(snapshot.ignoredPolicyCount, 2)
        XCTAssertEqual(snapshot.duplicatePolicyCount, 1)
        XCTAssertEqual(snapshot.exactPolicyCount, 3)
        XCTAssertEqual(snapshot.prefixPolicyCount, 1)
        XCTAssertEqual(snapshot.methodQualifiedPolicyCount, 3)
        XCTAssertEqual(snapshot.anyMethodPolicyCount, 1)
        XCTAssertEqual(snapshot.exemptPatternTotal, 4)
        XCTAssertEqual(snapshot.exemptPatternAccepted, 2)
        XCTAssertEqual(snapshot.exemptPatternIgnored, 2)
        XCTAssertTrue(snapshot.backendType.contains("AuthRateLimitStore"))
    }

    func testRuntimeDiagnosticsSnapshotReadsHeaderFlagsFromAppConfig() {
        setenv("AUTH_RATE_LIMIT_POLICIES", "/auth/login=5/60", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS", "true", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS", "false", 1)
        setenv("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS", "true", 1)

        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 5,
            windowSeconds: 30
        )
        let snapshot = middleware.runtimeDiagnosticsSnapshot()

        XCTAssertTrue(snapshot.emitPolicyHeaders)
        XCTAssertFalse(snapshot.emitBypassHeaders)
        XCTAssertTrue(snapshot.emitBypassReasonHeaders)
    }

    func testRuntimeDiagnosticsMetadataContainsStructuredFields() {
        setenv("AUTH_RATE_LIMIT_POLICIES", "POST:/auth/login=5/60,/auth/*=25/60", 1)
        setenv("AUTH_RATE_LIMIT_EXEMPT_PATHS", "/auth/health", 1)

        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 9,
            windowSeconds: 75
        )
        let metadata = middleware.runtimeDiagnosticsMetadata()

        XCTAssertEqual(metadata["auth_rate_limit_default_max_requests"]?.description, "9")
        XCTAssertEqual(metadata["auth_rate_limit_default_window_seconds"]?.description, "75")
        XCTAssertEqual(metadata["auth_rate_limit_policy_configured_count"]?.description, "2")
        XCTAssertEqual(metadata["auth_rate_limit_policy_method_qualified_count"]?.description, "1")
        XCTAssertEqual(metadata["auth_rate_limit_policy_prefix_count"]?.description, "1")
        XCTAssertEqual(metadata["auth_rate_limit_exempt_paths_total"]?.description, "1")
        XCTAssertEqual(metadata["auth_rate_limit_exempt_paths_accepted"]?.description, "1")
        XCTAssertNotNil(metadata["auth_rate_limit_backend_type"])
    }

    func testRuntimeDiagnosticsSnapshotDefaultsWhenNoPoliciesConfigured() {
        unsetenv("AUTH_RATE_LIMIT_POLICIES")
        unsetenv("AUTH_RATE_LIMIT_EXEMPT_PATHS")

        let middleware = AuthRateLimitMiddleware(
            store: AuthRateLimitStore(),
            maxRequests: 12,
            windowSeconds: 180
        )
        let snapshot = middleware.runtimeDiagnosticsSnapshot()

        XCTAssertEqual(snapshot.configuredPolicyCount, 0)
        XCTAssertEqual(snapshot.parsedPolicyCount, 0)
        XCTAssertEqual(snapshot.ignoredPolicyCount, 0)
        XCTAssertEqual(snapshot.exactPolicyCount, 0)
        XCTAssertEqual(snapshot.prefixPolicyCount, 0)
        XCTAssertEqual(snapshot.exemptPatternTotal, 0)
        XCTAssertEqual(snapshot.exemptPatternAccepted, 0)
        XCTAssertEqual(snapshot.exemptPatternIgnored, 0)
        XCTAssertEqual(snapshot.defaultMaxRequests, 12)
        XCTAssertEqual(snapshot.defaultWindowSeconds, 180)
    }
}
