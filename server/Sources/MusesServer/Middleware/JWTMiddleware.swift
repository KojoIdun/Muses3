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

    private let config: JWTManager.Configuration
    private let allowedClockSkewSeconds: Int
    private let requiredAnyScope: Set<String>
    private let bearerValidationFailureMode: BearerValidationFailureMode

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
            logging = logging.merging([
                "jwt_validation_failure_kind": failureKind.telemetryLabel,
                "jwt_validation_failure_code": failureCode,
                "jwt_bearer_failure_mode": failureModeLabel
            ])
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

    private func shouldRejectValidationFailure(_ error: Error) -> Bool {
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
}
