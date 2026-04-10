import XCTest
import XCTVapor
@testable import MusesServer

final class InternalActorConfigInteropTests: XCTestCase {
    override func tearDown() {
        unsetenv("ENABLE_INTERNAL_ACTOR_HEADERS")
        unsetenv("INTERNAL_ACTOR_SHARED_SECRET")
        super.tearDown()
    }

    func testInternalActorHeadersRemainDisabledByDefault() async throws {
        unsetenv("ENABLE_INTERNAL_ACTOR_HEADERS")
        unsetenv("INTERNAL_ACTOR_SHARED_SECRET")

        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> HTTPStatus in
            req.authenticatedActor == nil ? .ok : .internalServerError
        }

        try await app.testing().test(
            .GET,
            "/probe",
            beforeRequest: { req in
                req.headers.add(name: "x-actor-id", value: UUID().uuidString)
                req.headers.add(name: "x-actor-type", value: "user")
                req.headers.add(name: "x-internal-actor-secret", value: "anything")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )
    }

    func testInternalActorHeadersEnableFlagAcceptsOnVariant() async throws {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "on", 1)
        setenv("INTERNAL_ACTOR_SHARED_SECRET", "shared-secret", 1)

        let actorID = UUID()
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> HTTPStatus in
            req.authenticatedActor?.id == actorID ? .ok : .unauthorized
        }

        try await app.testing().test(
            .GET,
            "/probe",
            beforeRequest: { req in
                req.headers.add(name: "x-actor-id", value: actorID.uuidString)
                req.headers.add(name: "x-actor-type", value: "user")
                req.headers.add(name: "x-internal-actor-secret", value: "shared-secret")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )
    }

    func testInternalActorHeadersEnableFlagAcceptsYesVariant() async throws {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "yes", 1)
        setenv("INTERNAL_ACTOR_SHARED_SECRET", "shared-secret", 1)

        let actorID = UUID()
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> HTTPStatus in
            req.authenticatedActor?.id == actorID ? .ok : .unauthorized
        }

        try await app.testing().test(
            .GET,
            "/probe",
            beforeRequest: { req in
                req.headers.add(name: "x-actor-id", value: actorID.uuidString)
                req.headers.add(name: "x-actor-type", value: "user")
                req.headers.add(name: "x-internal-actor-secret", value: "shared-secret")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )
    }

    func testInternalActorHeadersEnableFlagAcceptsNumericOneVariant() async throws {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "1", 1)
        setenv("INTERNAL_ACTOR_SHARED_SECRET", "shared-secret", 1)

        let actorID = UUID()
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> HTTPStatus in
            req.authenticatedActor?.id == actorID ? .ok : .unauthorized
        }

        try await app.testing().test(
            .GET,
            "/probe",
            beforeRequest: { req in
                req.headers.add(name: "x-actor-id", value: actorID.uuidString)
                req.headers.add(name: "x-actor-type", value: "user")
                req.headers.add(name: "x-internal-actor-secret", value: "shared-secret")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )
    }

    func testInternalActorHeadersDoNotAuthWhenSecretIsWrong() async throws {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "true", 1)
        setenv("INTERNAL_ACTOR_SHARED_SECRET", "expected-secret", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> HTTPStatus in
            req.authenticatedActor == nil ? .ok : .internalServerError
        }

        try await app.testing().test(
            .GET,
            "/probe",
            beforeRequest: { req in
                req.headers.add(name: "x-actor-id", value: UUID().uuidString)
                req.headers.add(name: "x-actor-type", value: "user")
                req.headers.add(name: "x-internal-actor-secret", value: "wrong-secret")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )
    }

    func testInternalActorHeadersDoNotAuthWhenSecretConfiguredEmptyAfterTrim() async throws {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "true", 1)
        setenv("INTERNAL_ACTOR_SHARED_SECRET", "   ", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> HTTPStatus in
            req.authenticatedActor == nil ? .ok : .internalServerError
        }

        try await app.testing().test(
            .GET,
            "/probe",
            beforeRequest: { req in
                req.headers.add(name: "x-actor-id", value: UUID().uuidString)
                req.headers.add(name: "x-actor-type", value: "user")
                req.headers.add(name: "x-internal-actor-secret", value: "anything")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )
    }

    func testInternalActorHeadersDoNotAuthWhenActorIdInvalid() async throws {
        setenv("ENABLE_INTERNAL_ACTOR_HEADERS", "true", 1)
        setenv("INTERNAL_ACTOR_SHARED_SECRET", "shared-secret", 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(AuthenticatedActorMiddleware())
        app.get("probe") { req -> HTTPStatus in
            req.authenticatedActor == nil ? .ok : .internalServerError
        }

        try await app.testing().test(
            .GET,
            "/probe",
            beforeRequest: { req in
                req.headers.add(name: "x-actor-id", value: "not-a-uuid")
                req.headers.add(name: "x-actor-type", value: "user")
                req.headers.add(name: "x-internal-actor-secret", value: "shared-secret")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )
    }
}
