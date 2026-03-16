import Foundation // Required for UUID and basic Swift value types used by decoded payloads and route handlers.
import Fluent // Required because request-scoped database access is used indirectly through services that rely on req.db.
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

        auth.post("login", use: login) // POST /auth/login is the primary credential-entry endpoint.
        auth.post("verify", use: verify) // POST /auth/verify completes verification and issues session on success.
        auth.post("resend", use: resend) // POST /auth/resend sends a fresh verification code while cooldown rules are enforced in services.
        auth.post("signup", "start", use: signupStart) // POST /auth/signup/start creates a signup draft and sends the first verification code.
        auth.post("signup", "verify", use: signupVerify) // POST /auth/signup/verify confirms the draft-bound identifier code and advances signup.
        auth.post("signup", "resend", use: signupResendCode) // POST /auth/signup/resend sends a fresh draft-bound verification code with cooldown enforcement.
        auth.post("signup", "username", "check", use: signupUsernameCheck) // POST /auth/signup/username/check validates and temporarily reserves a username for the active signup draft.
        auth.post("signup", "password", use: signupPassword)
        auth.post("signup", "display-name", use: signupDisplayName) // POST /auth/signup/display-name validates and stores a non-unique display name for the active signup draft.
        auth.post("signup", "location", use: signupLocation) // POST /auth/signup/location stores explicit location permission choice and optional coarse location data for the active draft.
        auth.post("signup", "role", use: signupRole) // POST /auth/signup/role stores selected role and advances to interests.
        auth.post("signup", "interests", use: signupInterests) // POST /auth/signup/interests stores selected fashion interests and advances to profile photo.
        auth.post("signup", "profile-photo", use: signupProfilePhoto) // POST /auth/signup/profile-photo stores optional profile-photo state and advances to guidelines.
        auth.post("signup", "guidelines", "accept", use: signupAcceptGuidelines) // POST /auth/signup/guidelines/accept captures legal acceptance and finalizes draft->user promotion.
        auth.post("signup", "back", use: signupBack) // POST /auth/signup/back rolls the draft backward by one step and reverts step-owned data.

    }

    /// Handles POST /auth/login.
    func login(req: Request) async throws -> LoginResponseDTO { // Returns DTO that Vapor will encode as JSON for client consumption.

        let body = try req.content.decode(LoginRequestDTO.self) // Decode untrusted boundary payload into DTO so service receives typed input.
        let response = try await AuthService.login( // Delegate login rules to AuthService so controller remains thin and deterministic.
            request: body, // Pass decoded DTO exactly once after boundary decoding.
            req: req // Pass full request so service can access request-scoped dependencies.
        )

        return response // Return DTO directly because Vapor handles response serialization automatically.
    }

    /// Handles POST /auth/verify.
    func verify(req: Request) async throws -> LoginResponseDTO { // Reuses login-style response DTO so client auth flow remains unified.

        let body = try req.content.decode(VerifyCodeDTO.self) // Decode untrusted verification payload containing user id, code, and type.
        let response = try await VerificationService.verifyCode( // Delegate verification lifecycle rules to dedicated verification service.
            userID: body.userId, // Identify which user's verification record should be checked.
            submittedCode: body.code, // Pass raw submitted code so service can sanitize and verify it.
            type: body.type, // Pass verification channel so correct verification records are queried.
            req: req // Pass full request for access to req.db and future request-scoped services.
        )

        return response // Return token-bearing auth response on success.
    }

    /// Handles POST /auth/resend.
    func resend(req: Request) async throws -> HTTPStatus { // Returns status only because resend does not issue a session token.

        let body = try req.content.decode(ResendVerificationDTO.self) // Decode untrusted resend request payload containing target user id and type.
        try await VerificationService.resendVerificationCode( // Delegate resend policy to dedicated verification service so cooldown rules stay centralized.
            userID: body.userId, // Identify the user receiving the resent verification code.
            type: body.type, // Identify which verification channel should be resent.
            req: req // Pass full request through to service for request-scoped dependencies.
        )

        return .ok // 200 OK indicates resend flow completed successfully.
    }

    /// Handles POST /auth/signup/start.
    func signupStart(req: Request) async throws -> SignupStartResponseDTO { // Returns the created signup draft identity plus next-step metadata.

        let body = try req.content.decode(SignupStartRequestDTO.self) // Decode the untrusted signup-start boundary payload into a typed DTO.
        let response = try await AuthService.signupStart( // Delegate signup draft creation and first verification challenge generation to AuthService.
            request: body, // Pass the decoded DTO exactly once after boundary decoding.
            req: req // Pass full request so service can use request-scoped DB, queue, and transport dependencies.
        )

        return response // Return the signup-start response DTO so the client can continue into identifier verification.
    }

        /// Handles POST /auth/signup/verify.
    func signupVerify(req: Request) async throws -> SignupVerifyCodeResponseDTO { // Returns lightweight continuation info instead of a session because signup is not complete yet.

        let body = try req.content.decode(SignupVerifyCodeDTO.self) // Decode draft-bound verification payload containing draft id, code, and type.
        let response = try await VerificationService.verifySignupCode( // Delegate draft verification rules to VerificationService so attempt/expiry logic stays centralized.
            draftID: body.draftId, // Identify which signup draft is being verified.
            submittedCode: body.code, // Pass raw submitted code so the service can sanitize and verify it.
            type: body.type, // Pass verification channel so the correct draft challenge bucket is queried.
            req: req // Pass full request through for request-scoped database and transport dependencies.
        )

        return response // Return draft-continuation response so the client can move to the username step.
    }

        /// Handles POST /auth/signup/username/check.
    func signupUsernameCheck(req: Request) async throws -> SignupUsernameCheckResponseDTO { // Returns availability/reservation result plus next-step metadata.

        let body = try req.content.decode(SignupUsernameCheckRequestDTO.self) // Decode untrusted boundary payload into a typed DTO before business logic runs.
        let response = try await AuthService.signupUsernameCheck( // Delegate validation, availability checks, reservation, and draft progression to AuthService.
            request: body, // Pass decoded DTO exactly once after boundary decoding.
            req: req // Pass full request so service can use request-scoped dependencies.
        )

        return response // Return DTO directly because Vapor will encode it as JSON for the client.
    }
        /// Handles POST /auth/signup/password.
    func signupPassword(req: Request) async throws -> SignupPasswordResponseDTO {

        let body = try req.content.decode(SignupPasswordRequestDTO.self)

        let response = try await AuthService.signupPassword(
            request: body,
            req: req
        )

        return response
    }
        /// Handles POST /auth/signup/display-name.
    func signupDisplayName(req: Request) async throws -> SignupDisplayNameResponseDTO { // Returns accepted display-name value plus next-step metadata.

        let body = try req.content.decode(SignupDisplayNameRequestDTO.self) // Decode untrusted boundary payload into a typed DTO before business logic runs.

        let response = try await AuthService.signupDisplayName( // Delegate validation, sanitization, persistence, and step progression to AuthService.
            request: body, // Pass decoded DTO exactly once after boundary decoding.
            req: req // Pass full request so service can use request-scoped dependencies.
        )

        return response // Return DTO directly because Vapor will encode it as JSON for the client.
    }

    /// Handles POST /auth/signup/location.
    func signupLocation(req: Request) async throws -> SignupLocationResponseDTO { // Returns accepted location-permission state, optional coarse location values, and next-step metadata.

        let body = try req.content.decode(SignupLocationRequestDTO.self) // Decode untrusted boundary payload into a typed DTO before business logic runs.

        let response = try await AuthService.signupLocation( // Delegate validation, sanitization, persistence, and step progression to AuthService.
            request: body, // Pass decoded DTO exactly once after boundary decoding.
            req: req // Pass full request so service can use request-scoped dependencies.
        )

        return response // Return DTO directly because Vapor will encode it as JSON for the client.
    }

    /// Handles POST /auth/signup/role.
    func signupRole(req: Request) async throws -> SignupRoleResponseDTO {

        let body = try req.content.decode(SignupRoleRequestDTO.self)

        let response = try await AuthService.signupRole(
            request: body,
            req: req
        )

        return response
    }


    /// Handles POST /auth/signup/interests.
    func signupInterests(req: Request) async throws -> SignupInterestsResponseDTO {

        let body = try req.content.decode(SignupInterestsRequestDTO.self)

        let response = try await AuthService.signupInterests(
            request: body,
            req: req
        )

        return response
    }

    /// Handles POST /auth/signup/profile-photo.
    func signupProfilePhoto(req: Request) async throws -> SignupProfilePhotoResponseDTO {

        let body = try req.content.decode(SignupProfilePhotoRequestDTO.self)

        let response = try await AuthService.signupProfilePhoto(
            request: body,
            req: req
        )

        return response
    }

    /// Handles POST /auth/signup/guidelines/accept.
    func signupAcceptGuidelines(req: Request) async throws -> SignupGuidelinesAcceptResponseDTO {

        let body = try req.content.decode(SignupGuidelinesAcceptRequestDTO.self)

        let response = try await AuthService.signupAcceptGuidelines(
            request: body,
            req: req
        )

        return response
    }

    /// Handles POST /auth/signup/back.
    func signupBack(req: Request) async throws -> SignupBackResponseDTO {

        let body = try req.content.decode(SignupBackRequestDTO.self)

        let response = try await AuthService.signupBack(
            request: body,
            req: req
        )

        return response
    }

        /// Handles POST /auth/signup/resend.
    func signupResendCode(req: Request) async throws -> SignupResendCodeResponseDTO { // Returns authoritative timer data for draft verification resend UI.
    
        let body = try req.content.decode(SignupResendCodeRequestDTO.self) // Decode untrusted draft resend payload before any business logic runs.
    
        let response = try await VerificationService.resendSignupCode( // Delegate resend policy, cooldown enforcement, challenge replacement, and delivery to VerificationService.
            draftID: body.draftId, // Identify which signup draft should receive a fresh verification challenge.
            type: body.type, // Identify whether the resend is for email or phone verification.
            req: req // Pass full request so the service can use request-scoped database and transport dependencies.
        )
    
        return response // Return DTO directly so Vapor encodes cooldown and expiry timestamps for the client.
    }

}
