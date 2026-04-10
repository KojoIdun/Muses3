import Foundation
import Vapor

/// Temporary internal actor-injection middleware.
///
/// Security posture:
/// - Disabled by default.
/// - Must never be trusted for public internet traffic.
/// - Requires explicit opt-in env + shared secret header.
struct AuthenticatedActorMiddleware: AsyncMiddleware {
    private let enableInternalActorHeaders: Bool
    private let sharedSecret: String?

    init() {
        self.enableInternalActorHeaders = AppConfig.Auth.internalActorHeadersEnabled
        self.sharedSecret = AppConfig.Auth.internalActorSharedSecret
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard enableInternalActorHeaders else {
            return try await next.respond(to: request)
        }

        guard internalSecretMatches(request) else {
            return try await next.respond(to: request)
        }

        let actorID = request.headers.first(name: "x-actor-id").flatMap(UUID.init(uuidString:))
        let actorType = request.headers.first(name: "x-actor-type") ?? (actorID == nil ? nil : "user")

        if let actorID, let actorType {
            request.authenticatedActor = AuthenticatedActor(id: actorID, type: actorType, isAuthenticated: true)
            var correlation = request.correlationContext
            correlation = CorrelationContext(
                requestID: correlation.requestID,
                traceID: correlation.traceID,
                actorID: actorID,
                actorType: actorType,
                source: "internal_actor_header"
            )
            request.correlationContext = correlation
        }

        return try await next.respond(to: request)
    }

    private func internalSecretMatches(_ request: Request) -> Bool {
        guard
            let configured = sharedSecret?.trimmingCharacters(in: .whitespacesAndNewlines),
            configured.isEmpty == false
        else {
            return false
        }

        guard let provided = request.headers.first(name: "x-internal-actor-secret") else {
            return false
        }

        return provided == configured
    }
}

/// Authenticates bearer JWT access tokens and hydrates request actor context.
///
/// Important:
/// - Validation failures are intentionally non-throwing here so legacy session-token
///   middleware can still authenticate during migration windows.
struct JWTAccessTokenAuthMiddleware: AsyncMiddleware {
    private let config: JWTManager.Configuration
    private let allowedClockSkewSeconds: Int

    init(
        config: JWTManager.Configuration = JWTManager.configuration(),
        allowedClockSkewSeconds: Int = Int(AppConfig.Auth.clockSkewSeconds)
    ) {
        self.config = config
        self.allowedClockSkewSeconds = max(0, allowedClockSkewSeconds)
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard request.authenticatedActor.isAuthenticated == false else {
            return try await next.respond(to: request)
        }

        guard let token = request.headers.bearerAuthorization?.token, token.isEmpty == false else {
            return try await next.respond(to: request)
        }

        if let claims = try? JWTManager.validateAccessToken(
            token,
            config: config,
            allowedClockSkewSeconds: allowedClockSkewSeconds
        ),
           let userID = UUID(uuidString: claims.sub) {
            request.authenticatedActor = AuthenticatedActor(id: userID, type: "user", isAuthenticated: true)
            var correlation = request.correlationContext
            correlation = CorrelationContext(
                requestID: correlation.requestID,
                traceID: correlation.traceID,
                actorID: userID,
                actorType: "user",
                source: "jwt_access_token"
            )
            request.correlationContext = correlation
        }

        return try await next.respond(to: request)
    }

    private func internalSecretMatches(_ request: Request) -> Bool {
        guard
            let configured = sharedSecret?.trimmingCharacters(in: .whitespacesAndNewlines),
            configured.isEmpty == false
        else {
            return false
        }

        guard let provided = request.headers.first(name: "x-internal-actor-secret") else {
            return false
        }

        return provided == configured
    }
}

/// Authenticates bearer JWT access tokens and hydrates request actor context.
///
/// Important:
/// - Validation failures are intentionally non-throwing here so legacy session-token
///   middleware can still authenticate during migration windows.
struct JWTAccessTokenAuthMiddleware: AsyncMiddleware {
    private let config: JWTManager.Configuration
    private let allowedClockSkewSeconds: Int

    init(
        config: JWTManager.Configuration = JWTManager.configuration(),
        allowedClockSkewSeconds: Int = Int(AppConfig.Auth.clockSkewSeconds)
    ) {
        self.config = config
        self.allowedClockSkewSeconds = max(0, allowedClockSkewSeconds)
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard request.authenticatedActor.isAuthenticated == false else {
            return try await next.respond(to: request)
        }

        guard let token = request.headers.bearerAuthorization?.token, token.isEmpty == false else {
            return try await next.respond(to: request)
        }

        if let claims = try? JWTManager.validateAccessToken(
            token,
            config: config,
            allowedClockSkewSeconds: allowedClockSkewSeconds
        ),
           let userID = UUID(uuidString: claims.sub) {
            request.authenticatedActor = AuthenticatedActor(id: userID, type: "user", isAuthenticated: true)
            var correlation = request.correlationContext
            correlation = CorrelationContext(
                requestID: correlation.requestID,
                traceID: correlation.traceID,
                actorID: userID,
                actorType: "user",
                source: "jwt_access_token"
            )
            request.correlationContext = correlation
        }

        return try await next.respond(to: request)
    }

    private func internalSecretMatches(_ request: Request) -> Bool {
        guard
            let configured = sharedSecret?.trimmingCharacters(in: .whitespacesAndNewlines),
            configured.isEmpty == false
        else {
            return false
        }

        guard let provided = request.headers.first(name: "x-internal-actor-secret") else {
            return false
        }

        return provided == configured
    }
}

/// Authenticates bearer JWT access tokens and hydrates request actor context.
///
/// Important:
/// - Validation failures are intentionally non-throwing here so legacy session-token
///   middleware can still authenticate during migration windows.
struct JWTAccessTokenAuthMiddleware: AsyncMiddleware {
    private let config: JWTManager.Configuration
    private let allowedClockSkewSeconds: Int

    init(
        config: JWTManager.Configuration = JWTManager.configuration(),
        allowedClockSkewSeconds: Int = Int(AppConfig.Auth.clockSkewSeconds)
    ) {
        self.config = config
        self.allowedClockSkewSeconds = max(0, allowedClockSkewSeconds)
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard let token = request.headers.bearerAuthorization?.token, token.isEmpty == false else {
            return try await next.respond(to: request)
        }

        if let claims = try? JWTManager.validateAccessToken(
            token,
            config: config,
            allowedClockSkewSeconds: allowedClockSkewSeconds
        ),
           let userID = UUID(uuidString: claims.sub) {
            request.authenticatedActor = AuthenticatedActor(id: userID, type: "user", isAuthenticated: true)
            var correlation = request.correlationContext
            correlation = CorrelationContext(
                requestID: correlation.requestID,
                traceID: correlation.traceID,
                actorID: userID,
                actorType: "user",
                source: "jwt_access_token"
            )
            request.correlationContext = correlation
        }

        return try await next.respond(to: request)
    }

    private func internalSecretMatches(_ request: Request) -> Bool {
        guard
            let configured = sharedSecret?.trimmingCharacters(in: .whitespacesAndNewlines),
            configured.isEmpty == false
        else {
            return false
        }

        guard let provided = request.headers.first(name: "x-internal-actor-secret") else {
            return false
        }

        return provided == configured
    }
}

/// Authenticates bearer JWT access tokens and hydrates request actor context.
///
/// Important:
/// - Validation failures are intentionally non-throwing here so legacy session-token
///   middleware can still authenticate during migration windows.
struct JWTAccessTokenAuthMiddleware: AsyncMiddleware {
    private let config: JWTManager.Configuration
    private let allowedClockSkewSeconds: Int

    init(
        config: JWTManager.Configuration = JWTManager.configuration(),
        allowedClockSkewSeconds: Int = Int(AppConfig.Auth.clockSkewSeconds)
    ) {
        self.config = config
        self.allowedClockSkewSeconds = max(0, allowedClockSkewSeconds)
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard let token = request.headers.bearerAuthorization?.token, token.isEmpty == false else {
            return try await next.respond(to: request)
        }

        if let claims = try? JWTManager.validateAccessToken(
            token,
            config: config,
            allowedClockSkewSeconds: allowedClockSkewSeconds
        ),
           let userID = UUID(uuidString: claims.sub) {
            request.authenticatedActor = AuthenticatedActor(id: userID, type: "user", isAuthenticated: true)
            var correlation = request.correlationContext
            correlation = CorrelationContext(
                requestID: correlation.requestID,
                traceID: correlation.traceID,
                actorID: userID,
                actorType: "user",
                source: "jwt_access_token"
            )
            request.correlationContext = correlation
        }

        return try await next.respond(to: request)
    }

    private func internalSecretMatches(_ request: Request) -> Bool {
        guard
            let configured = sharedSecret?.trimmingCharacters(in: .whitespacesAndNewlines),
            configured.isEmpty == false
        else {
            return false
        }

        guard let provided = request.headers.first(name: "x-internal-actor-secret") else {
            return false
        }

        return provided == configured
    }
}
