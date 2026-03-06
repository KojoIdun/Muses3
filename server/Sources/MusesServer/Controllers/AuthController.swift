import Foundation // Required for UUID and basic Swift types used in request payloads and routing.
import Fluent // Required because we pass req.db into AuthService which performs Fluent queries.
import Vapor // Required for RouteCollection, Request decoding, and returning HTTP-friendly DTO responses.

/// Controller responsible for authentication endpoints.
/// This controller must remain thin: decode input, call AuthService, return DTOs.
struct AuthController: RouteCollection { // RouteCollection lets Vapor register grouped endpoints in a single place.

    /// Registers all auth routes under `/auth`.
    func boot(routes: any RoutesBuilder) throws { // `any RoutesBuilder` matches your existing style and avoids breaking compilation.

        let auth = routes.grouped("auth") // Groups all routes under the /auth prefix so the API stays organized and predictable.

        // POST /auth/login
        // Existing endpoint (must remain stable so your iOS client and curl tests keep working).
        auth.post("login", use: login) // Maps POST /auth/login to login(req:).

        // POST /auth/verify
        // New endpoint: user submits OTP code; server verifies and issues session token.
        auth.post("verify", use: verify) // Maps POST /auth/verify to verify(req:).

        // POST /auth/resend
        // New endpoint: resend OTP code (cooldown + anti-spam enforced in AuthService).
        auth.post("resend", use: resend) // Maps POST /auth/resend to resend(req:).
    }

    /// Handles POST /auth/login.
    /// - Important: This uses DTOs for the network boundary and never returns database models directly.
    func login(req: Request) async throws -> LoginResponseDTO { // Returns a DTO that Vapor encodes as JSON.

        // Decode request JSON into the request DTO.
        // This is untrusted input; AuthService will sanitize and validate again.
        let body = try req.content.decode(LoginRequestDTO.self) // Decode may throw if JSON shape is wrong.

        // Delegate all business rules (password verification, verification gating, session issuance).
        let response = try await AuthService.login(request: body, db: req.db) // Service owns security decisions and DB behavior.

        // Return DTO directly; Vapor will encode to JSON.
        return response // Contains userId + token or verificationRequired flag depending on state.
    }

    /// Handles POST /auth/verify.
    /// This endpoint completes the verification flow and returns a session token on success.
    func verify(req: Request) async throws -> LoginResponseDTO { // We reuse LoginResponseDTO so the client has one common “auth response”.

        // Decode untrusted request payload.
        let body = try req.content.decode(VerifyCodeDTO.self) // Contains userId + code + type.

        // Delegate verification + session issuance to AuthService so rules stay centralized.
        let response = try await AuthService.verifyCode( // AuthService verifies attempts/expiry and updates User flags.
            userID: body.userId, // Identifies which user is verifying.
            submittedCode: body.code, // User-submitted OTP code (sanitized inside AuthService).
            type: body.type, // Verification channel (e.g., "email").
            db: req.db // Request-scoped database handle to ensure correct transaction context.
        )

        // Return token-bearing response so the client can enter the app immediately.
        return response // Token is non-nil on successful verification.
    }

    /// Handles POST /auth/resend.
    /// This endpoint triggers a resend of the OTP code, respecting cooldown and anti-spam checks.
    func resend(req: Request) async throws -> HTTPStatus { // We return status only; the client doesn’t need a new token here.

        // Decode untrusted request payload.
        let body = try req.content.decode(ResendVerificationDTO.self) // Contains userId + type.

        // Delegate resend behavior to AuthService to keep policy consistent with login-triggered code generation.
        try await AuthService.resendVerificationCode( // Service enforces resendAfter cooldown and any future rate limits.
            userID: body.userId, // Identifies which user receives the code.
            type: body.type, // Identifies which channel to resend (email for now).
            db: req.db // DB handle so service can query latest code and user destination.
        )

        // If we reach here, resend succeeded.
        return .ok // 200 OK signals resend accepted/sent.
    }
}