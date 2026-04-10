import Foundation
import XCTVapor
@testable import MusesServer

final class AuthenticatedActorMiddlewareTests: XCTestCase {
    private struct ProbeResponse: Content {
        let isAuthenticated: Bool
        let actorType: String
        let actorID: String
        let source: String?
    }

    private func makeApp() -> Application {
        let app = Application(.testing)
        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorType: req.authenticatedActor.type,
                actorID: req.authenticatedActor.id.uuidString,
                source: req.correlationContext.source
            )
        }
        return app
    }

    func testHeadersAreIgnoredWhenInternalOptInIsDisabled() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": nil,
            "INTERNAL_ACTOR_SHARED_SECRET": nil
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let spoofedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: spoofedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "user")
            }, afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
                XCTAssertNil(payload.source)
            })
        }
    }

    func testHeadersAreIgnoredWhenSecretDoesNotMatch() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let spoofedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: spoofedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "user")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "wrong-secret")
            }, afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
                XCTAssertNil(payload.source)
            })
        }
    }

    func testHeadersAuthenticateOnlyWhenOptInAndSecretMatch() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "service")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "expected-secret")
            }, afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertTrue(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "service")
                XCTAssertEqual(payload.actorID, injectedActorID)
                XCTAssertEqual(payload.source, "internal_actor_header")
            })
        }
    }

    func testSecretComparisonAcceptsTrimmedProvidedHeader() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "service")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "  expected-secret  ")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertTrue(payload.isAuthenticated)
                XCTAssertEqual(payload.actorID, injectedActorID)
                XCTAssertEqual(payload.source, "internal_actor_header")
            })
        }
    }

    func testSecretComparisonRejectsWhitespaceOnlyProvidedHeader() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "service")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "   ")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
                XCTAssertNil(payload.source)
            })
        }
    }

    func testSecretComparisonRejectsMissingHeaderEvenWhenEnabled() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "service")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
            })
        }
    }

    func testSecretComparisonRejectsSimilarLengthMismatch() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "service")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "expected-secrex")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
            })
        }
    }

    func testSecretComparisonRejectsDifferentLengthMismatch() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "service")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "expected-secret-extra")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
            })
        }
    }

    func testValidSecretButInvalidActorUUIDDoesNotAuthenticate() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: "not-a-uuid")
                request.headers.replaceOrAdd(name: "x-actor-type", value: "service")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "expected-secret")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
                XCTAssertNil(payload.source)
            })
        }
    }

    func testValidSecretAndMissingActorTypeDefaultsToUser() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "expected-secret")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertTrue(payload.isAuthenticated)
                XCTAssertEqual(payload.actorID, injectedActorID)
                XCTAssertEqual(payload.actorType, "user")
            })
        }
    }

    func testValidSecretAndWhitespaceActorTypeDefaultsToUser() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "   ")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "expected-secret")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertTrue(payload.isAuthenticated)
                XCTAssertEqual(payload.actorID, injectedActorID)
                XCTAssertEqual(payload.actorType, "user")
            })
        }
    }

    func testValidSecretTrimsActorTypeValue() async throws {
        await withEnvironment([
            "ENABLE_INTERNAL_ACTOR_HEADERS": "true",
            "INTERNAL_ACTOR_SHARED_SECRET": "expected-secret"
        ]) {
            let app = makeApp()
            defer { app.shutdown() }

            let injectedActorID = UUID().uuidString
            try await app.testing().test(.GET, "probe", beforeRequest: { request in
                request.headers.replaceOrAdd(name: "x-actor-id", value: injectedActorID)
                request.headers.replaceOrAdd(name: "x-actor-type", value: "  service  ")
                request.headers.replaceOrAdd(name: "x-internal-actor-secret", value: "expected-secret")
            }, afterResponse: { response async in
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertTrue(payload.isAuthenticated)
                XCTAssertEqual(payload.actorID, injectedActorID)
                XCTAssertEqual(payload.actorType, "service")
            })
        }
    }

    private func withEnvironment(_ values: [String: String?], run: () async throws -> Void) async rethrows {
        var original: [String: String?] = [:]
        for (key, value) in values {
            original[key] = ProcessInfo.processInfo.environment[key]
            if let value {
                setenv(key, value, 1)
            } else {
                unsetenv(key)
            }
        }

        defer {
            for (key, value) in original {
                if let value {
                    setenv(key, value, 1)
                } else {
                    unsetenv(key)
                }
            }
        }

        try await run()
    }
}
