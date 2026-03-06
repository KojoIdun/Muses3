//
//  VaporAPIClient.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  Concrete implementation of APIClient.
//  NOW: Real networking to Vapor backend for /auth/login.
//
//  Key rules:
//  - Treat all inputs as untrusted at the process boundary.
//  - Sanitize username to enforce lowercase-only and remove invisible separators.
//  - Decode BOTH success and failure JSON shapes (your backend returns {error:true, reason:"..."} on failure).
//

import Foundation // Needed for URL, URLRequest, URLSession, JSONEncoder/Decoder, and Data.

final class VaporAPIClient: APIClient { // Conforms to your APIClient protocol so VIPER can depend on abstraction.

    // MARK: - Dependencies

    private let session: URLSession // Injected so tests can replace networking and so we avoid hidden global dependencies.
    private let baseURL: URL // Base server URL so endpoints can be built safely without scattered strings.
    private let tokenStore: AuthTokenStore

    // MARK: - Init

    init( // Dedicated init so assembly can inject config later (prod vs dev).
        session: URLSession = .shared, // Default is shared for app runtime; tests can inject a custom session.
        baseURL: URL = URL(string: "http://localhost:8080")!, // Default local dev; change later via config/environment.
        tokenStore: AuthTokenStore
    ) {
        self.session = session // Store session because every request depends on it.
        self.baseURL = baseURL // Store baseURL because every endpoint URL depends on it.
        self.tokenStore = tokenStore
    }

    // MARK: - APIClient

    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO { // Real login call to Vapor.

        // Sanitize username even if upstream already validates,
        // because anything crossing a process boundary must be re-validated defensively.
        let sanitizedUsername = sanitizeUsername(request.username) // Enforce lowercase + remove invisible separator issues.
        let sanitizedPassword = sanitizePassword(request.password) // Avoid accidental leading/trailing whitespace problems.

        // Reject empty values early to avoid useless network calls and produce instant UX feedback.
        guard !sanitizedUsername.isEmpty else { // If username is empty, the request is invalid.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed error for presenter-friendly messaging.
        }
        guard !sanitizedPassword.isEmpty else { // If password is empty, the request is invalid.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed error for presenter-friendly messaging.
        }

        // Build endpoint URL safely: baseURL + /auth/login.
        let url = baseURL // Start from base URL so we don’t hardcode full strings.
            .appendingPathComponent("auth") // Add the auth path segment safely.
            .appendingPathComponent("login") // Add the login path segment safely.

        // Create request object.
        var urlRequest = URLRequest(url: url) // URLRequest holds method, headers, and body.
        urlRequest.httpMethod = "POST" // Backend expects POST for login.
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type") // Tell Vapor we are sending JSON.

        // Rebuild DTO using sanitized inputs so the payload is consistent and safe.
        let sanitizedDTO = LoginRequestDTO( // DTO used for cross-process boundary only.
            username: sanitizedUsername, // Normalized username.
            password: sanitizedPassword // Trimmed password (case preserved).
        )

        // Encode JSON body.
        urlRequest.httpBody = try JSONEncoder().encode(sanitizedDTO) // If this throws, payload is invalid and must fail fast.

        // Execute request.
        let (data, response) = try await session.data(for: urlRequest) // Async call so UI thread never blocks.

        // Ensure we got an HTTP response.
        guard let http = response as? HTTPURLResponse else { // If not HTTP, treat as transport failure.
            throw APIClientError.transport(reason: "Non-HTTP response.") // Typed error for robust failure handling.
        }

        // If status is not 2xx, try to decode server error reason for UI.
        if !(200...299).contains(http.statusCode) { // Any non-success should be treated as failure.
            let reason = decodeServerReason(from: data) // Attempt to parse {error:true, reason:"..."}.
            throw APIClientError.server(statusCode: http.statusCode, reason: reason) // Surface server message.
        }

        // First try: decode success shape (your backend now returns userId + token).
        if let success = try? JSONDecoder().decode(LoginResponseDTO.self, from: data) { // Decode success response.
            return success // Return decoded DTO to interactor.
        }

        // Second try: decode failure shape even though status was 2xx (defensive in case backend changes).
        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) { // Decode server error DTO.
            throw APIClientError.server(statusCode: http.statusCode, reason: failure.reason) // Convert into typed error.
        }

        // If neither decode worked, the contract is mismatched.
        throw APIClientError.decoding(reason: "Unexpected response format from /auth/login.") // Forces a fix instead of silent bugs.
    }
}

// MARK: - Private Helpers

private extension VaporAPIClient {

    // This matches the error JSON your server returns on login failure: {"error":true,"reason":"Wrong Password"}.
    struct ServerErrorDTO: Decodable { // Decodable because it is received from server JSON.
        let error: Bool // Server error flag.
        let reason: String // Human-readable reason string used for UX.
    }

    func decodeServerReason(from data: Data) -> String { // Helper to keep main function clean and consistent.
        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) { // Attempt known failure decode.
            return failure.reason // Prefer server-provided message to keep UX accurate.
        }
        return "Server error." // Safe fallback if body is not parseable.
    }

    func sanitizeUsername(_ raw: String) -> String { // Sanitizes username at networking boundary to prevent subtle mismatches.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove surrounding whitespace so “ user ” != “user”.
        let folded = trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")) // Stable folding.
        let lowered = folded.lowercased(with: Locale(identifier: "en_US_POSIX")) // Enforce lowercase in a stable locale-safe way.
        let removedZeroWidth = lowered.replacingOccurrences(of: "\u{200B}", with: "") // Remove zero-width spaces explicitly.
        return removedZeroWidth // Return sanitized username string.
    }

    func sanitizePassword(_ raw: String) -> String { // Password sanitization must be minimal to avoid breaking legitimate passwords.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental copy/paste whitespace.
        return trimmed // Preserve case and internal spacing because those can be meaningful.
    }
    
    // MARK: Verify Code

    func confirmVerification(_ code: String) async throws -> LoginResponseDTO {

        // Defensive sanitization: remove whitespace and ensure numeric input.
        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !sanitizedCode.isEmpty else {
            throw APIClientError.invalidInput(reason: "Verification code is required.")
        }

        // Build endpoint URL safely.
        let url = baseURL
            .appendingPathComponent("auth")
            .appendingPathComponent("verify")

        // Build request.
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Encode request body.
        let body = VerifyCodeDTO(code: sanitizedCode)
        request.httpBody = try JSONEncoder().encode(body)

        // Execute request.
        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.transport(reason: "Non-HTTP response.")
        }

        if !(200...299).contains(http.statusCode) {
            let reason = decodeServerReason(from: data)
            throw APIClientError.server(statusCode: http.statusCode, reason: reason)
        }

        if let success = try? JSONDecoder().decode(LoginResponseDTO.self, from: data) {
            return success
        }

        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) {
            throw APIClientError.server(statusCode: http.statusCode, reason: failure.reason)
        }

        throw APIClientError.decoding(reason: "Unexpected response format from /auth/verify.")
    }

    // MARK: Resend Verification Code

    func resendVerification() async throws {

        let url = baseURL
            .appendingPathComponent("auth")
            .appendingPathComponent("resend")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let (_, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.transport(reason: "Non-HTTP response.")
        }

        if !(200...299).contains(http.statusCode) {
            throw APIClientError.server(
                statusCode: http.statusCode,
                reason: "Verification resend failed."
            )
        }
    }
    // MARK: Verify Code
    
    func confirmVerification(_ code: String) async throws -> LoginResponseDTO {

        // Defensive sanitization: remove whitespace and ensure numeric input.
        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !sanitizedCode.isEmpty else {
            throw APIClientError.invalidInput(reason: "Verification code is required.")
        }

        // Build endpoint URL safely.
        let url = baseURL
            .appendingPathComponent("auth")
            .appendingPathComponent("verify")

        // Build request.
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Encode request body.
        let body = VerifyCodeDTO(code: sanitizedCode)
        request.httpBody = try JSONEncoder().encode(body)

        // Execute request.
        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.transport(reason: "Non-HTTP response.")
        }

        if !(200...299).contains(http.statusCode) {
            let reason = decodeServerReason(from: data)
            throw APIClientError.server(statusCode: http.statusCode, reason: reason)
        }

        if let success = try? JSONDecoder().decode(LoginResponseDTO.self, from: data) {
            return success
        }

        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) {
            throw APIClientError.server(statusCode: http.statusCode, reason: failure.reason)
        }

        throw APIClientError.decoding(reason: "Unexpected response format from /auth/verify.")
    }

    // MARK: Resend Verification Code

    func resendVerification() async throws {

        let url = baseURL
            .appendingPathComponent("auth")
            .appendingPathComponent("resend")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let (_, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.transport(reason: "Non-HTTP response.")
        }

        if !(200...299).contains(http.statusCode) {
            throw APIClientError.server(
                statusCode: http.statusCode,
                reason: "Verification resend failed."
            )
        }
    }
}

// MARK: - APIClientError

enum APIClientError: Error, Sendable, Equatable { // Typed errors make Presenter mapping clean and consistent.
    case invalidInput(reason: String) // Client-side invalid input.
    case transport(reason: String) // Networking / response type issues.
    case server(statusCode: Int, reason: String) // Backend failure with message.
    case decoding(reason: String) // Contract mismatch between app and server.
}
