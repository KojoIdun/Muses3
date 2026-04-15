import Foundation // Required for UUID and basic Swift value types used by decoded payloads and route handlers.
import Fluent // Required because request-scoped database access is used indirectly through services that rely on req.db.
import Logging // Required for explicit auth rate-limit backend selection logger labels when middleware is enabled.
import Vapor // Required for RouteCollection, Request decoding, HTTP status responses, and Vapor routing APIs.

/// Controller responsible for authentication endpoints.
///
/// This controller must remain thin:
/// - decode request DTOs
/// - call services
/// - return DTOs / statuses
///
/// Controllers should not contain business logic because business rules must stay testable and reusable in services.
struct AuthController: RouteCollection { // RouteCollection allows grouped route registration in a single cohesive controller unit.

    /// Registers authentication routes under `/auth`.
    func boot(routes: any RoutesBuilder) throws { // Uses your existing `any RoutesBuilder` style so integration with current project remains stable.

        let auth = routes.grouped("auth") // Group all auth endpoints under /auth so route organization stays consistent and predictable.
        let publicAuth = authPublicRateLimitGroup(from: auth)

        publicAuth.post("login", use: login) // POST /auth/login is the primary credential-entry endpoint.
        publicAuth.post("verify", use: verify) // POST /auth/verify completes verification and issues session on success.
        publicAuth.post("resend", use: resend) // POST /auth/resend sends a fresh verification code while cooldown rules are enforced in services.
        publicAuth.post("refresh", use: refreshSession) // POST /auth/refresh rotates refresh token and returns a new access token pair.
        publicAuth.post("signup", "start", use: signupStart) // POST /auth/signup/start creates a signup draft and sends the first verification code.
        publicAuth.post("signup", "verify", use: signupVerify) // POST /auth/signup/verify confirms the draft-bound identifier code and advances signup.
        publicAuth.post("signup", "resend", use: signupResendCode) // POST /auth/signup/resend sends a fresh draft-bound verification code with cooldown enforcement.
        publicAuth.post("signup", "username", "check", use: signupUsernameCheck) // POST /auth/signup/username/check validates and temporarily reserves a username for the active signup draft.
        publicAuth.post("signup", "password", use: signupPassword)
        publicAuth.post("signup", "display-name", use: signupDisplayName) // POST /auth/signup/display-name validates and stores a non-unique display name for the active signup draft.
        publicAuth.post("signup", "location", use: signupLocation) // POST /auth/signup/location stores explicit location permission choice and optional coarse location data for the active draft.
        publicAuth.post("signup", "role", use: signupRole) // POST /auth/signup/role stores selected role and advances to interests.
        publicAuth.post("signup", "interests", use: signupInterests) // POST /auth/signup/interests stores selected fashion interests and advances to profile photo.
        publicAuth.post("signup", "profile-photo", use: signupProfilePhoto) // POST /auth/signup/profile-photo stores optional profile-photo state and advances to guidelines.
        publicAuth.post("signup", "guidelines", "accept", use: signupAcceptGuidelines) // POST /auth/signup/guidelines/accept captures legal acceptance and finalizes draft->user promotion.
        publicAuth.post("signup", "back", use: signupBack) // POST /auth/signup/back rolls the draft backward by one step and reverts step-owned data.
        let protectedAuth = auth.grouped(AuthGuardMiddleware())
        protectedAuth.get("sessions", use: listSessions)
        protectedAuth.post("sessions", "revoke", use: revokeSession)
        protectedAuth.post("sessions", "revoke-others", use: revokeOtherSessions)
        protectedAuth.post("sessions", "revoke-all", use: revokeAllSessions)
        protectedAuth.post("logout", use: logout) // POST /auth/logout revokes the current authenticated session token.
        protectedAuth.post("device-token", use: registerDeviceToken) // POST /auth/device-token stores a device push token for the authenticated user.

    }

    /// Handles POST /auth/login.
    func login(req: Request) async throws -> LoginResponseDTO { // Returns DTO that Vapor will encode as JSON for client consumption.
        try await withControllerTelemetry(req: req, action: "login") {
            let body = try req.content.decode(LoginRequestDTO.self) // Decode untrusted boundary payload into DTO so service receives typed input.
            return try await AuthService.login( // Delegate login rules to AuthService so controller remains thin and deterministic.
                request: body, // Pass decoded DTO exactly once after boundary decoding.
                req: req // Pass full request so service can access request-scoped dependencies.
            )
        }
    }

    /// Handles POST /auth/verify.
    func verify(req: Request) async throws -> LoginResponseDTO { // Reuses login-style response DTO so client auth flow remains unified.
        try await withControllerTelemetry(req: req, action: "verify") {
            let body = try req.content.decode(VerifyCodeDTO.self) // Decode untrusted verification payload containing user id, code, and type.
            return try await VerificationService.verifyCode( // Delegate verification lifecycle rules to dedicated verification service.
                userID: body.userId, // Identify which user's verification record should be checked.
                submittedCode: body.code, // Pass raw submitted code so service can sanitize and verify it.
                type: body.type, // Pass verification channel so correct verification records are queried.
                req: req // Pass full request for access to req.db and future request-scoped services.
            )
        }
    }


    /// Handles POST /auth/refresh.
    func refreshSession(req: Request) async throws -> RefreshSessionResponseDTO {
        let payload = try req.content.decode(RefreshSessionRequestDTO.self)
        return try await SessionSecurityService.rotateAuthTokenBundle(
            refreshToken: payload.refreshToken,
            req: req
        )
    }

    /// Handles POST /auth/resend.
    func resend(req: Request) async throws -> VerificationResendResponseDTO { // Returns authoritative resend timing so clients can render cooldown/expiry from server truth.
        try await withControllerTelemetry(req: req, action: "resend") {
            let body = try req.content.decode(ResendVerificationDTO.self) // Decode untrusted resend request payload containing target user id and type.
            return try await VerificationService.resendVerificationCode( // Delegate resend policy to dedicated verification service so cooldown rules stay centralized.
                userID: body.userId, // Identify the user receiving the resent verification code.
                type: body.type, // Identify which verification channel should be resent.
                req: req // Pass full request through to service for request-scoped dependencies.
            )
        }
    }

    /// Handles POST /auth/signup/start.
    func signupStart(req: Request) async throws -> SignupStartResponseDTO { // Returns the created signup draft identity plus next-step metadata.
        try await withControllerTelemetry(req: req, action: "signup_start") {
            let body = try req.content.decode(SignupStartRequestDTO.self) // Decode the untrusted signup-start boundary payload into a typed DTO.
            return try await AuthService.signupStart( // Delegate signup draft creation and first verification challenge generation to AuthService.
                request: body, // Pass the decoded DTO exactly once after boundary decoding.
                req: req // Pass full request so service can use request-scoped DB, queue, and transport dependencies.
            )
        }
    }

        /// Handles POST /auth/signup/verify.
    func signupVerify(req: Request) async throws -> SignupVerifyCodeResponseDTO { // Returns lightweight continuation info instead of a session because signup is not complete yet.
        try await withControllerTelemetry(req: req, action: "signup_verify") {
            let body = try req.content.decode(SignupVerifyCodeDTO.self) // Decode draft-bound verification payload containing draft id, code, and type.
            return try await VerificationService.verifySignupCode( // Delegate draft verification rules to VerificationService so attempt/expiry logic stays centralized.
                draftID: body.draftId, // Identify which signup draft is being verified.
                submittedCode: body.code, // Pass raw submitted code so the service can sanitize and verify it.
                type: body.type, // Pass verification channel so the correct draft challenge bucket is queried.
                req: req // Pass full request through for request-scoped database and transport dependencies.
            )
        }
    }

        /// Handles POST /auth/signup/username/check.
    func signupUsernameCheck(req: Request) async throws -> SignupUsernameCheckResponseDTO { // Returns availability/reservation result plus next-step metadata.
        try await withControllerTelemetry(req: req, action: "signup_username_check") {
            let body = try req.content.decode(SignupUsernameCheckRequestDTO.self) // Decode untrusted boundary payload into a typed DTO before business logic runs.
            return try await AuthService.signupUsernameCheck( // Delegate validation, availability checks, reservation, and draft progression to AuthService.
                request: body, // Pass decoded DTO exactly once after boundary decoding.
                req: req // Pass full request so service can use request-scoped dependencies.
            )
        }
    }
        /// Handles POST /auth/signup/password.
    func signupPassword(req: Request) async throws -> SignupPasswordResponseDTO {
        try await withControllerTelemetry(req: req, action: "signup_password") {
            let body = try req.content.decode(SignupPasswordRequestDTO.self)
            return try await AuthService.signupPassword(
                request: body,
                req: req
            )
        }
    }
        /// Handles POST /auth/signup/display-name.
    func signupDisplayName(req: Request) async throws -> SignupDisplayNameResponseDTO { // Returns accepted display-name value plus next-step metadata.
        try await withControllerTelemetry(req: req, action: "signup_display_name") {
            let body = try req.content.decode(SignupDisplayNameRequestDTO.self) // Decode untrusted boundary payload into a typed DTO before business logic runs.
            return try await AuthService.signupDisplayName( // Delegate validation, sanitization, persistence, and step progression to AuthService.
                request: body, // Pass decoded DTO exactly once after boundary decoding.
                req: req // Pass full request so service can use request-scoped dependencies.
            )
        }
    }

    /// Handles POST /auth/signup/location.
    func signupLocation(req: Request) async throws -> SignupLocationResponseDTO { // Returns accepted location-permission state, optional coarse location values, and next-step metadata.
        try await withControllerTelemetry(req: req, action: "signup_location") {
            let body = try req.content.decode(SignupLocationRequestDTO.self) // Decode untrusted boundary payload into a typed DTO before business logic runs.
            return try await AuthService.signupLocation( // Delegate validation, sanitization, persistence, and step progression to AuthService.
                request: body, // Pass decoded DTO exactly once after boundary decoding.
                req: req // Pass full request so service can use request-scoped dependencies.
            )
        }
    }

    /// Handles POST /auth/signup/role.
    func signupRole(req: Request) async throws -> SignupRoleResponseDTO {
        try await withControllerTelemetry(req: req, action: "signup_role") {
            let body = try req.content.decode(SignupRoleRequestDTO.self)
            return try await AuthService.signupRole(
                request: body,
                req: req
            )
        }
    }


    /// Handles POST /auth/signup/interests.
    func signupInterests(req: Request) async throws -> SignupInterestsResponseDTO {
        try await withControllerTelemetry(req: req, action: "signup_interests") {
            let body = try req.content.decode(SignupInterestsRequestDTO.self)
            return try await AuthService.signupInterests(
                request: body,
                req: req
            )
        }
    }

    /// Handles POST /auth/signup/profile-photo.
    func signupProfilePhoto(req: Request) async throws -> SignupProfilePhotoResponseDTO {
        try await withControllerTelemetry(req: req, action: "signup_profile_photo") {
            let body = try req.content.decode(SignupProfilePhotoRequestDTO.self)
            return try await AuthService.signupProfilePhoto(
                request: body,
                req: req
            )
        }
    }

    /// Handles POST /auth/signup/guidelines/accept.
    func signupAcceptGuidelines(req: Request) async throws -> SignupGuidelinesAcceptResponseDTO {
        try await withControllerTelemetry(req: req, action: "signup_guidelines_accept") {
            let body = try req.content.decode(SignupGuidelinesAcceptRequestDTO.self)
            return try await AuthService.signupAcceptGuidelines(
                request: body,
                req: req
            )
        }
    }

    /// Handles POST /auth/signup/back.
    func signupBack(req: Request) async throws -> SignupBackResponseDTO {
        try await withControllerTelemetry(req: req, action: "signup_back") {
            let body = try req.content.decode(SignupBackRequestDTO.self)
            return try await AuthService.signupBack(
                request: body,
                req: req
            )
        }
    }

        /// Handles POST /auth/signup/resend.
    func signupResendCode(req: Request) async throws -> SignupResendCodeResponseDTO { // Returns authoritative timer data for draft verification resend UI.
        try await withControllerTelemetry(req: req, action: "signup_resend_code") {
            let body = try req.content.decode(SignupResendCodeRequestDTO.self) // Decode untrusted draft resend payload before any business logic runs.
            return try await VerificationService.resendSignupCode( // Delegate resend policy, cooldown enforcement, challenge replacement, and delivery to VerificationService.
                draftID: body.draftId, // Identify which signup draft should receive a fresh verification challenge.
                type: body.type, // Identify whether the resend is for email or phone verification.
                req: req // Pass full request so the service can use request-scoped database and transport dependencies.
            )
        }
    }



    /// Handles POST /auth/logout.
    func logout(req: Request) async throws -> LogoutResponseDTO {
        let actor = req.authenticatedActor
        let current = SessionSecurityService.currentSessionIdentity(from: req)
        return try await SessionSecurityService.logoutCurrentSession(
            userID: actor.id,
            currentSessionID: current.sessionID,
            req: req
        )
    }

    /// Handles GET /auth/sessions.
    func listSessions(req: Request) async throws -> ListSessionsResponseDTO {
        let actor = req.authenticatedActor

        return try await SessionSecurityService.listSessions(for: actor.id, req: req)
    }

    /// Handles POST /auth/sessions/revoke.
    func revokeSession(req: Request) async throws -> RevokeSessionResponseDTO {
        let actor = req.authenticatedActor

        let payload = try req.content.decode(RevokeSessionRequestDTO.self)
        return try await SessionSecurityService.revokeSession(
            userID: actor.id,
            sessionID: payload.sessionID,
            reason: payload.reason,
            req: req
        )
    }


    /// Handles POST /auth/sessions/revoke-others.
    func revokeOtherSessions(req: Request) async throws -> RevokeOtherSessionsResponseDTO {
        let actor = req.authenticatedActor

        let current = SessionSecurityService.currentSessionIdentity(from: req)
        return try await SessionSecurityService.revokeOtherSessions(
            userID: actor.id,
            currentSessionID: current.sessionID,
            reason: "user_requested_revoke_others",
            req: req
        )
    }

    /// Handles POST /auth/sessions/revoke-all.
    func revokeAllSessions(req: Request) async throws -> RevokeSessionsResponseDTO {
        let actor = req.authenticatedActor

        let revokedCount = try await SessionSecurityService.revokeAll(
            for: actor.id,
            reason: "user_requested_revoke_all",
            req: req
        )

        try await req.application.auditService.record(
            AuditDescriptor(
                action: "auth.session.revoke_all",
                targetType: "user",
                targetID: actor.id.uuidString,
                result: "success",
                actorUserID: actor.id,
                actorType: actor.type,
                metadata: ["revoked_count": String(revokedCount)]
            ),
            on: req
        )

        return RevokeSessionsResponseDTO(revokedCount: revokedCount, reason: "user_requested_revoke_all")
    }

    /// Handles POST /auth/device-token.
    func registerDeviceToken(req: Request) async throws -> RegisterDevicePushTokenResponseDTO {
        let actor = req.authenticatedActor
        let payload = try req.content.decode(RegisterDevicePushTokenRequestDTO.self)
        return try await DevicePushTokenService.register(
            userID: actor.id,
            token: payload.token,
            platform: payload.platform,
            req: req
        )
    }

    private func authPublicRateLimitGroup(from auth: any RoutesBuilder) -> any RoutesBuilder {
        guard AppConfig.Auth.RateLimit.enabled else {
            return auth
        }

        let backendLogger = Logger(label: "auth.rate_limit.backend")
        let effectivePoliciesRaw = AppConfig.Auth.RateLimit.effectivePoliciesRaw
        backendLogger.notice(
            "Auth public route limiter enabled",
            metadata: [
                "auth_rate_limit_profile": .string(AppConfig.Auth.RateLimit.profile.rawValue),
                "auth_rate_limit_backend": .string(AppConfig.Auth.RateLimit.backend),
                "auth_rate_limit_policy_source": .string(effectivePoliciesRaw == nil ? "default" : "configured_or_profile")
            ]
        )

        let limiter = AuthRateLimitMiddleware(
            store: AuthRateLimitBackendSelector.makeStore(logger: backendLogger),
            maxRequests: AppConfig.Auth.RateLimit.maxRequests,
            windowSeconds: AppConfig.Auth.RateLimit.windowSeconds,
            pathPolicies: AuthRateLimitMiddleware.parsePolicies(effectivePoliciesRaw)
        )
        return auth.grouped(limiter)
    }

    private func withControllerTelemetry<T>(req: Request, action: String, operation: () async throws -> T) async throws -> T {
        let correlation = req.correlationContext
        let startedAt = DispatchTime.now()
        await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.auth, eventName: "auth.controller.request.accepted", correlation: correlation, metadata: ["action": action, "route": req.url.path, "method": req.method.rawValue])

        do {
            let result = try await operation()
            let durationMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt.uptimeNanoseconds) / 1_000_000
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.auth, eventName: "auth.controller.response.completed", correlation: correlation, metadata: ["action": action, "route": req.url.path, "method": req.method.rawValue, "status": "200", "duration_ms": String(format: "%.2f", durationMs)])
            return result
        } catch {
            let durationMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt.uptimeNanoseconds) / 1_000_000
            let status = (error as? any AbortError)?.status ?? .internalServerError
            let eventName: String
            if status == .badRequest {
                eventName = "auth.controller.validation.failed"
            } else if status == .unauthorized || status == .forbidden {
                eventName = "auth.controller.auth.denied"
            } else {
                eventName = "auth.controller.response.failed"
            }
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.auth, eventName: eventName, severity: status.code >= 500 ? .error : .warning, correlation: correlation, metadata: ["action": action, "route": req.url.path, "method": req.method.rawValue, "status": String(status.code), "duration_ms": String(format: "%.2f", durationMs), "error": String(reflecting: error)])
            throw error
        }
    }

}
