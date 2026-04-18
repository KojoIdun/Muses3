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
        let providedActorType = request.headers.first(name: "x-actor-type")?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let actorType = (providedActorType?.isEmpty == false ? providedActorType : nil) ?? (actorID == nil ? nil : "user")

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

        guard
            let providedRaw = request.headers.first(name: "x-internal-actor-secret"),
            providedRaw.isEmpty == false
        else {
            return false
        }
        let provided = providedRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard provided.isEmpty == false else { return false }

        return constantTimeEquals(provided, configured)
    }

    private func constantTimeEquals(_ lhs: String, _ rhs: String) -> Bool {
        let lhsBytes = Array(lhs.utf8)
        let rhsBytes = Array(rhs.utf8)
        let count = max(lhsBytes.count, rhsBytes.count)
        var diff = UInt8(lhsBytes.count == rhsBytes.count ? 0 : 1)

        for index in 0..<count {
            let left = index < lhsBytes.count ? lhsBytes[index] : 0
            let right = index < rhsBytes.count ? rhsBytes[index] : 0
            diff |= left ^ right
        }

        return diff == 0
    }
}

/// Authenticates bearer JWT access tokens and hydrates request actor context.
///
/// Important:
/// - Validation failures are intentionally non-throwing to preserve middleware
///   composability and avoid converting malformed bearer tokens into transport errors.
struct JWTAccessTokenAuthMiddleware: AsyncMiddleware {
    enum BearerValidationFailureMode: Equatable {
        case passthrough
        case unauthorized
        case unauthorizedTokenOnly
    }

    enum FailureTelemetryLevel: Equatable {
        case none
        case kind
        case kindAndCode
    }

    private let config: JWTManager.Configuration
    private let allowedClockSkewSeconds: Int
    private let requiredAnyScope: Set<String>
    private let bearerValidationFailureMode: BearerValidationFailureMode
    private let failureTelemetryLevel: FailureTelemetryLevel

    init(
        config: JWTManager.Configuration = JWTManager.configuration(),
        allowedClockSkewSeconds: Int = Int(AppConfig.Auth.clockSkewSeconds),
        requiredAnyScope: [String] = [],
        bearerValidationFailureMode: BearerValidationFailureMode = {
            switch AppConfig.Auth.JWT.bearerValidationFailureMode {
            case .passthrough:
                return .passthrough
            case .unauthorized:
                return .unauthorized
            case .unauthorizedTokenOnly:
                return .unauthorizedTokenOnly
            }
        }(),
        failureTelemetryLevel: FailureTelemetryLevel = {
            switch AppConfig.Auth.JWT.failureTelemetryLevel {
            case .none:
                return .none
            case .kind:
                return .kind
            case .kindAndCode:
                return .kindAndCode
            }
        }()
    ) {
        self.config = config
        self.allowedClockSkewSeconds = max(0, allowedClockSkewSeconds)
        self.requiredAnyScope = Set(
            requiredAnyScope
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { $0.isEmpty == false }
        )
        self.bearerValidationFailureMode = bearerValidationFailureMode
        self.failureTelemetryLevel = failureTelemetryLevel
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard request.authenticatedActor.isAuthenticated == false else {
            return try await next.respond(to: request)
        }

        guard let token = request.headers.bearerAuthorization?.token, token.isEmpty == false else {
            return try await next.respond(to: request)
        }

        do {
            let claims = try JWTManager.validateAccessToken(
                token,
                config: config,
                allowedClockSkewSeconds: allowedClockSkewSeconds
            )
            guard scopeAllowed(claims.scope), let userID = UUID(uuidString: claims.sub) else {
                return try await next.respond(to: request)
            }

            // Check whether the session has been explicitly revoked in the database.
            // JWT signature + expiry alone are insufficient — a revoked session should
            // not continue to authenticate requests for its remaining TTL window.
            // Fail-open (allow) when the session row is absent so a DB outage does not
            // lock out all users; fail-closed (reject) only when revokedAt is set.
            if let sessionID = UUID(uuidString: claims.sid),
               let session = try? await Session.find(sessionID, on: request.db),
               session.revokedAt != nil {
                switch bearerValidationFailureMode {
                case .passthrough:
                    return try await next.respond(to: request)
                case .unauthorized, .unauthorizedTokenOnly:
                    throw Abort(.unauthorized, reason: "Session has been revoked")
                }
            }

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
        } catch {
            let failureKind = JWTManager.classifyValidationFailure(error)
            let failureCode = JWTManager.validationFailureCode(error)
            var logging = request.loggingContext
            logging = logging.merging(makeFailureMetadata(kind: failureKind, code: failureCode))
            request.loggingContext = logging

            if shouldRejectValidationFailure(error) {
                throw Abort(.unauthorized, reason: "Invalid bearer token")
            }
        }

        return try await next.respond(to: request)
    }

    private func scopeAllowed(_ scopes: [String]) -> Bool {
        guard requiredAnyScope.isEmpty == false else { return true }

        let normalizedScopes = Set(
            scopes
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { $0.isEmpty == false }
        )
        return requiredAnyScope.isDisjoint(with: normalizedScopes) == false
    }

    private func shouldRejectValidationFailure(_ error: any Error) -> Bool {
        switch bearerValidationFailureMode {
        case .passthrough:
            return false
        case .unauthorized:
            return true
        case .unauthorizedTokenOnly:
            let kind = JWTManager.classifyValidationFailure(error)
            switch kind {
            case .tokenIntegrity, .configuration:
                return true
            case .tokenClaims, .tokenTiming, .unknown:
                return false
            }
        }
    }

    private var failureModeLabel: String {
        switch bearerValidationFailureMode {
        case .passthrough:
            return "passthrough"
        case .unauthorized:
            return "unauthorized"
        case .unauthorizedTokenOnly:
            return "unauthorized_token_only"
        }
    }

    private func makeFailureMetadata(
        kind: JWTManager.ValidationFailureKind,
        code: String
    ) -> [String: String] {
        var metadata: [String: String] = [
            "jwt_bearer_failure_mode": failureModeLabel
        ]

        switch failureTelemetryLevel {
        case .none:
            return metadata
        case .kind:
            metadata["jwt_validation_failure_kind"] = kind.telemetryLabel
            return metadata
        case .kindAndCode:
            metadata["jwt_validation_failure_kind"] = kind.telemetryLabel
            metadata["jwt_validation_failure_code"] = code
            return metadata
        }
    }
}
