//
//  VaporAPIClient.swift
//  Muses3
//
//  Real networking implementation for the current authentication slice.
//
//  Architectural role:
//  - Implements the APIClient protocol.
//  - Owns HTTP request construction for auth endpoints.
//  - Sanitizes untrusted outbound user input at the boundary.
//  - Converts transport/server/decoding failures into typed client errors.
//
//  Important:
//  - This file should not contain feature presentation logic.
//  - This file should not decide app navigation.
//  - This file should only translate between app DTOs and HTTP.
//

import Foundation // Needed for URL, URLRequest, URLSession, JSONEncoder, JSONDecoder, Data, and timeout configuration.

final class VaporAPIClient: APIClient { // Concrete implementation of the app's networking boundary for the current auth slice.
    
    // MARK: - Dependencies
    
    private let session: URLSession // Injected session keeps networking testable and prevents hidden global transport coupling.
    private let baseURL: URL // Stored base URL ensures endpoints are built from one trusted root.
    private let tokenStore: AuthTokenStore // Stored token persistence boundary allows future authenticated endpoints to attach Authorization safely.
    
    
    // MARK: - Constants
    
    private let requestTimeout: TimeInterval = 30 // Central timeout keeps requests from hanging forever and gives the UI predictable failure behavior.
    
    
    // MARK: - Init
    
    init(
        session: URLSession = .shared, // Shared session is acceptable for runtime while still allowing tests to inject a mocked session.
        baseURL: URL = URL(string: "http://localhost:8080")!, // Current local backend root remains the default development target.
        tokenStore: AuthTokenStore // Token store is injected so the client never reaches into global state.
    ) {
        self.session = session // Persist transport dependency because every request execution depends on it.
        self.baseURL = baseURL // Persist base URL because all auth endpoints are derived from this root.
        self.tokenStore = tokenStore // Persist token store because authenticated requests will depend on it now or in upcoming slices.
    }
    
    
    // MARK: - Login
    
    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO {
        
        let sanitizedUsername = sanitizeUsername(request.username) // Normalize username at the network boundary so payloads match backend lookup expectations.
        let sanitizedPassword = sanitizePassword(request.password) // Apply minimal password sanitation so accidental outer whitespace does not cause avoidable auth failures.
        
        guard sanitizedUsername.isEmpty == false else { // Stop before networking if the username boundary value is empty after sanitation.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed invalid-input error lets the presenter show a deterministic message.
        }
        
        guard sanitizedPassword.isEmpty == false else { // Stop before networking if the password boundary value is empty after sanitation.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed invalid-input error prevents pointless server calls.
        }
        
        let sanitizedRequest = LoginRequestDTO(
            username: sanitizedUsername, // Send the normalized lowercase username expected by the backend login service.
            password: sanitizedPassword // Send the minimally sanitized password exactly once across the network boundary.
        )
        
        return try await sendJSONRequest(
            pathComponents: ["auth", "login"], // This request targets the current login endpoint defined by the backend controller.
            method: "POST", // Login mutates authentication state and is correctly modeled as POST.
            body: sanitizedRequest, // Encode the sanitized login DTO as the outbound JSON body.
            requiresAuthorization: false, // Login must not require an existing token because it is the session-entry endpoint.
            responseType: LoginResponseDTO.self, // The backend currently returns LoginResponseDTO for login success / verification-required paths.
            decodingFailureReason: "Unexpected response format from /auth/login." // Loud failure message helps catch contract drift quickly.
        )
    }
    
    
    // MARK: - Verify Code
    
    func confirmVerification(
        userID: UUID,
        code: String,
        type: String
    ) async throws -> LoginResponseDTO {
        
        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so pasted codes behave predictably at the boundary.
        let sanitizedType = sanitizeVerificationType(type) // Normalize the verification channel so only known supported channel strings leave the client.
        
        guard sanitizedCode.isEmpty == false else { // Reject empty verification codes before making a network call.
            throw APIClientError.invalidInput(reason: "Verification code is required.") // Typed invalid-input error improves presenter behavior.
        }
        
        guard sanitizedType.isEmpty == false else { // Reject empty or unsupported verification channels before making a network call.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error protects against invalid client state.
        }
        
        let requestBody = VerifyCodeDTO(
            userId: userID, // Include the authoritative user identifier the backend needs to locate verification records.
            code: sanitizedCode, // Send the sanitized OTP string exactly once across the network boundary.
            type: sanitizedType // Send the normalized verification channel so the backend checks the correct bucket.
        )
        
        return try await sendJSONRequest(
            pathComponents: ["auth", "verify"], // This request targets the current verification endpoint defined by the backend controller.
            method: "POST", // Verification mutates auth state and may create a session, so POST is correct.
            body: requestBody, // Encode the channel-aware verification DTO as the outbound JSON body.
            requiresAuthorization: false, // Verification currently happens before a token exists, so auth header must not be required.
            responseType: LoginResponseDTO.self, // Successful verification currently reuses the login-style auth response DTO.
            decodingFailureReason: "Unexpected response format from /auth/verify." // Loud failure message helps catch contract drift immediately.
        )
    }
    
    
    // MARK: - Resend Verification
    
    func resendVerification(
        userID: UUID,
        type: String
    ) async throws {
        
        let sanitizedType = sanitizeVerificationType(type) // Normalize the verification channel at the boundary so only supported values are sent.
        
        guard sanitizedType.isEmpty == false else { // Reject empty or unsupported channel values before causing delivery side effects server-side.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }
        
        let requestBody = ResendVerificationDTO(
            userId: userID, // Include the user requesting the new verification code.
            type: sanitizedType // Include the normalized verification channel so the backend resends the correct delivery path.
        )
        
        try await sendEmptySuccessRequest(
            pathComponents: ["auth", "resend"], // This request targets the current resend endpoint defined by the backend controller.
            method: "POST", // Resend causes side effects and is correctly modeled as POST.
            body: requestBody, // Encode the resend DTO as the outbound JSON body.
            requiresAuthorization: false // Resend currently occurs before a token exists, so auth header must not be required.
        )
    }
}


// MARK: - Private Request Pipeline

private extension VaporAPIClient {
    
    struct ServerErrorDTO: Decodable { // Mirrors the backend's error envelope so server-side reasons can be surfaced safely to the app.
        let error: Bool // Included because the backend currently emits this field in error payloads.
        let reason: String // Human-readable reason field provides a better user-safe message than a generic fallback.
    }
    
    func sendJSONRequest<RequestBody: Encodable, ResponseBody: Decodable>(
        pathComponents: [String], // Array form prevents fragile string concatenation when building endpoint URLs.
        method: String, // Explicit HTTP method keeps this helper reusable for current and future auth endpoints.
        body: RequestBody?, // Optional body supports both body-bearing and body-less JSON requests if needed later.
        requiresAuthorization: Bool, // Helper can attach auth only when the endpoint truly requires it.
        responseType: ResponseBody.Type, // Strong typing ensures the caller declares the expected response contract explicitly.
        decodingFailureReason: String // Caller-specific decoding failure text makes contract drift easier to diagnose.
    ) async throws -> ResponseBody {
        
        let request = try makeRequest(
            pathComponents: pathComponents, // Build from structured path segments so endpoint construction stays safe and consistent.
            method: method, // Carry method into the request builder so all transport details stay centralized.
            body: body, // Encode the request body centrally so every endpoint gets the same behavior.
            requiresAuthorization: requiresAuthorization // Authorization attachment should happen in one place, not repeated in each endpoint method.
        )
        
        let data = try await perform(request) // Execute the HTTP request through the central transport pipeline so error handling stays uniform.
        
        if let success = try? JSONDecoder().decode(responseType, from: data) { // Attempt typed success decode first because successful calls should follow the declared contract.
            return success // Return the typed decoded payload so the caller can continue auth flow deterministically.
        }
        
        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) { // Defensive fallback decode catches cases where the backend body is actually an error envelope.
            throw APIClientError.server(statusCode: 200, reason: failure.reason) // Convert unexpected error-envelope content into a typed server error instead of pretending decode succeeded.
        }
        
        throw APIClientError.decoding(reason: decodingFailureReason) // Fail loudly when the success body does not match the expected DTO shape.
    }
    
    func sendEmptySuccessRequest<RequestBody: Encodable>(
        pathComponents: [String], // Array form prevents fragile string concatenation when building endpoint URLs.
        method: String, // Explicit HTTP method keeps helper behavior deterministic.
        body: RequestBody?, // Optional body keeps this helper reusable for future body-less success-only endpoints.
        requiresAuthorization: Bool // Authorization attachment remains centralized here instead of being repeated at call sites.
    ) async throws {
        
        let request = try makeRequest(
            pathComponents: pathComponents, // Build the endpoint URL from safe path segments.
            method: method, // Carry the explicit HTTP method into centralized request creation.
            body: body, // Encode the body centrally so all empty-success requests behave the same way.
            requiresAuthorization: requiresAuthorization // Authorization attachment stays centralized for consistency and future reuse.
        )
        
        _ = try await perform(request) // Successful completion is enough because this endpoint only needs HTTP success, not a decoded payload.
    }
    
    func makeRequest<RequestBody: Encodable>(
        pathComponents: [String], // Safe path-segment array avoids brittle string concatenation and accidental malformed URLs.
        method: String, // Explicit method keeps request semantics visible to the caller.
        body: RequestBody?, // Optional body lets the helper support both body and no-body calls.
        requiresAuthorization: Bool // Determines whether an Authorization header should be attached from secure token storage.
    ) throws -> URLRequest {
        
        let url = try buildURL(pathComponents: pathComponents) // Build the final endpoint URL once through a single validated path builder.
        
        var request = URLRequest(url: url) // Create the mutable request object that will carry method, headers, timeout, and body.
        request.httpMethod = method // Set the explicit method because request behavior depends on it server-side.
        request.timeoutInterval = requestTimeout // Enforce a central timeout so the app does not hang indefinitely on network issues.
        request.setValue("application/json", forHTTPHeaderField: "Accept") // Always declare JSON expectation because this client currently talks to JSON endpoints.
        
        if body != nil { // Only attach a JSON content type when a JSON body actually exists.
            request.setValue("application/json", forHTTPHeaderField: "Content-Type") // This keeps headers accurate and avoids misleading body metadata.
        }
        
        if requiresAuthorization { // Only attach auth when the endpoint truly requires it.
            
            guard let token = tokenStore.read() else {
                throw APIClientError.unauthorized(reason: "Missing authentication token.")
            }

            let sanitizedToken = token.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            
            guard sanitizedToken.isEmpty == false else { // Refuse to build an authorized request without a usable token because that would guarantee server rejection.
                throw APIClientError.unauthorized(reason: "Missing authentication token.") // Typed unauthorized error keeps caller behavior predictable.
            }
            
            request.setValue("Bearer \(sanitizedToken)", forHTTPHeaderField: "Authorization") // Attach bearer token in the standard header form for authenticated endpoints.
        }
        
        if let body { // Only encode a request body when a body payload was actually provided.
            request.httpBody = try JSONEncoder().encode(body) // Encode body centrally so every endpoint gets the same JSON encoding behavior.
        }
        
        return request // Return the fully configured request so execution can happen in the transport helper.
    }
    
    func buildURL(pathComponents: [String]) throws -> URL {
        
        guard pathComponents.isEmpty == false else { // Prevent empty endpoint construction because that would silently target the base URL incorrectly.
            throw APIClientError.invalidInput(reason: "Endpoint path is required.") // Typed invalid-input error makes configuration mistakes visible immediately.
        }
        
        var url = baseURL // Start from the configured base URL because every endpoint must derive from one trusted root.
        
        for component in pathComponents { // Append one path component at a time so URL joining remains safe and predictable.
            let sanitizedComponent = component.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental whitespace so endpoint segments are normalized.
            
            guard sanitizedComponent.isEmpty == false else { // Reject empty path components so malformed endpoint arrays fail loudly.
                throw APIClientError.invalidInput(reason: "Endpoint path contains an empty component.") // Typed invalid-input error catches programming mistakes early.
            }
            
            url.appendPathComponent(sanitizedComponent) // Safe path-component append avoids manual slash handling bugs.
        }
        
        return url // Return the final endpoint URL after all segments have been appended safely.
    }
    
    func perform(_ request: URLRequest) async throws -> Data {
        
        let (data, response) = try await session.data(for: request) // Execute the request asynchronously so transport work never blocks the UI thread.
        
        guard let http = response as? HTTPURLResponse else { // Ensure the transport produced a real HTTP response before inspecting status.
            throw APIClientError.transport(reason: "Non-HTTP response.") // Typed transport error keeps low-level failures distinguishable from server failures.
        }
        
        guard (200...299).contains(http.statusCode) else { // Treat all non-success statuses as backend failures because success decoding should only happen on 2xx.
            let reason = decodeServerReason(from: data) // Attempt to decode the backend's error reason before falling back to a generic message.
            throw APIClientError.server(statusCode: http.statusCode, reason: reason) // Bubble the server failure up as a typed error for presenter/interactor handling.
        }
        
        return data // Return successful response bytes so the caller can decode the declared response type.
    }
    
    func decodeServerReason(from data: Data) -> String { // Centralized backend error decoding keeps all request helpers consistent.
        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) { // Prefer the known backend error envelope when it is present.
            return failure.reason // Surface the backend-provided human-readable reason because it is usually the most specific safe message.
        }
        
        return "Server error." // Fall back to a generic message when the backend body is absent or not decodable.
    }
    
    func sanitizeUsername(_ raw: String) -> String { // Username sanitation must match your lowercase-username policy and remove invisible edge cases.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so pasted usernames behave predictably.
        let folded = trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")) // Use stable locale-aware folding to reduce normalization mismatches.
        let lowered = folded.lowercased(with: Locale(identifier: "en_US_POSIX")) // Enforce lowercase using a stable locale so case mapping stays deterministic.
        let removedZeroWidth = lowered.replacingOccurrences(of: "\u{200B}", with: "") // Remove zero-width spaces explicitly because they can silently break credential matching.
        return removedZeroWidth // Return the normalized username that will cross the network boundary.
    }
    
    func sanitizePassword(_ raw: String) -> String { // Password sanitation must remain minimal because internal characters may be intentional.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace only so copy/paste errors are corrected without changing intended password content.
        return trimmed // Preserve internal spacing and case because password semantics depend on exact character content.
    }
    
    func sanitizeVerificationType(_ raw: String) -> String { // Verification-channel sanitation protects the backend from unsupported free-form channel strings.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so picker/copied values behave consistently.
        let lowered = trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.
        
        if lowered == "email" { // Only allow currently supported email verification to leave the client.
            return lowered // Return normalized supported value.
        }
        
        if lowered == "phone" { // Only allow currently supported phone verification to leave the client.
            return lowered // Return normalized supported value.
        }
        
        return "" // Unsupported values collapse to empty so the public methods can reject them with a typed invalid-input error.
    }
}
