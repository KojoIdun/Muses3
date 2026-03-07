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
}