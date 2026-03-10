/*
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

import Foundation // Needed for URL, URLRequest, URLSession, JSONEncoder, JSONDecoder, Data, timeout configuration, Locale, and ISO8601 date formatting.

final class VaporAPIClient: APIClient { // Concrete implementation of the app's networking boundary for the current auth slice.

    // MARK: - Dependencies

    private let session: URLSession // Injected session keeps networking testable and prevents hidden global transport coupling.
    private let baseURL: URL // Stored base URL ensures endpoints are built from one trusted root.
    private let tokenStore: AuthTokenStore // Stored token persistence boundary allows future authenticated endpoints to attach Authorization safely.

    // MARK: - Constants

    private let requestTimeout: TimeInterval = 30 // Central timeout keeps requests from hanging forever and gives the UI predictable failure behavior.

    // MARK: - JSON Coding

    private let encoder: JSONEncoder // Shared encoder keeps all outbound JSON behavior consistent across every endpoint in this client.
    private let decoder: JSONDecoder // Shared decoder keeps all inbound JSON behavior consistent across every endpoint in this client.

    // MARK: - Init

    init(
        session: URLSession = .shared, // Shared session is acceptable for runtime while still allowing tests to inject a mocked session.
        baseURL: URL = URL(string: "http://10.0.0.219:8080")!, // Current local backend root remains the default development target.
        tokenStore: AuthTokenStore // Token store is injected so the client never reaches into global state.
    ) {
        self.session = session // Persist transport dependency because every request execution depends on it.
        self.baseURL = baseURL // Persist base URL because all auth endpoints are derived from this root.
        self.tokenStore = tokenStore // Persist token store because authenticated requests will depend on it now or in upcoming slices.

        let encoder = JSONEncoder() // Create one shared encoder so date formatting and JSON output stay identical across requests.
        encoder.dateEncodingStrategy = .iso8601 // Encode Date as ISO-8601 string because backend signup-start currently expects birthday in string form, not numeric timestamp.

        let decoder = JSONDecoder() // Create one shared decoder so response decoding stays identical across requests.
        decoder.dateDecodingStrategy = .iso8601 // Decode ISO-8601 strings consistently for any response DTOs that include dates now or later.

        self.encoder = encoder // Store configured encoder so request-body encoding always uses the same date strategy.
        self.decoder = decoder // Store configured decoder so response/error decoding always uses the same date strategy.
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

    // MARK: - Existing User Verify Code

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

    // MARK: - Existing User Resend Verification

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

    // MARK: - Signup Start

    func startSignup(
        _ request: SignupStartRequestDTO
    ) async throws -> SignupStartResponseDTO {

        let sanitizedMethod = sanitizeVerificationType(request.method) // Signup currently supports the same email/phone channel values as verification.
        let sanitizedEmail = sanitizeEmail(request.email) // Normalize email boundary value if the email path is selected.
        let sanitizedPhone = sanitizePhone(request.phone) // Normalize phone boundary value if the phone path is selected.

        guard sanitizedMethod.isEmpty == false else { // Reject unsupported signup methods before making a request.
            throw APIClientError.invalidInput(reason: "Signup method is required.") // Typed invalid-input error keeps feature state deterministic.
        }

        if sanitizedMethod == "email" { // Email flow requires a non-empty sanitized email and no phone dependency.
            guard let sanitizedEmail, sanitizedEmail.isEmpty == false else {
                throw APIClientError.invalidInput(reason: "Email is required.") // Client should fail fast before hitting the server with an incomplete email flow.
            }
        }

        if sanitizedMethod == "phone" { // Phone flow requires a non-empty sanitized phone and no email dependency.
            guard let sanitizedPhone, sanitizedPhone.isEmpty == false else {
                throw APIClientError.invalidInput(reason: "Phone is required.") // Client should fail fast before hitting the server with an incomplete phone flow.
            }
        }

        let requestBody = SignupStartRequestDTO(
            birthday: request.birthday, // Preserve the user-selected birthday exactly because the server owns final age validation.
            method: sanitizedMethod, // Send the normalized supported signup method.
            email: sanitizedEmail, // Send normalized email when present.
            phone: sanitizedPhone // Send normalized phone when present.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "start"], // Exact backend route for creating a signup draft and first verification challenge.
            method: "POST", // Signup start creates draft-bound server state and must be POST.
            body: requestBody, // Encode the sanitized signup-start DTO as JSON.
            requiresAuthorization: false, // Signup start occurs before authentication exists.
            responseType: SignupStartResponseDTO.self, // Backend returns draft identity plus next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/start." // Loud failure text helps catch contract drift early.
        )
    }

    // MARK: - Signup Username Check

    func checkSignupUsername(
        _ request: SignupUsernameCheckRequestDTO
    ) async throws -> SignupUsernameCheckResponseDTO {

        let sanitizedUsername = sanitizeUsername(request.username) // Username must be normalized before availability checks so client and server compare the same canonical value.

        guard sanitizedUsername.isEmpty == false else { // Reject empty usernames before the request is sent.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed invalid-input error keeps the presenter simple.
        }

        let requestBody = SignupUsernameCheckRequestDTO(
            draftId: request.draftId, // Preserve authoritative draft identity so the server can bind the reservation to the correct draft.
            username: sanitizedUsername // Send normalized username for availability and reservation.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "username", "check"], // Exact backend route for username validation and reservation.
            method: "POST", // Username check reserves server-side draft state and must be POST.
            body: requestBody, // Encode request DTO.
            requiresAuthorization: false, // Draft signup is still unauthenticated.
            responseType: SignupUsernameCheckResponseDTO.self, // Backend returns reservation and next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/username/check." // Helps catch DTO drift immediately.
        )
    }

    // MARK: - Signup Password

    func submitSignupPassword(
        _ request: SignupPasswordRequestDTO
    ) async throws -> SignupPasswordResponseDTO {

        let sanitizedPassword = sanitizePassword(request.password) // Keep password sanitation minimal while trimming accidental outer whitespace.

        guard sanitizedPassword.isEmpty == false else { // Reject empty password before making a network call.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed invalid-input error improves presenter mapping.
        }

        let requestBody = SignupPasswordRequestDTO(
            draftId: request.draftId, // Preserve authoritative draft identity.
            password: sanitizedPassword // Send minimally sanitized password for server-side hashing and policy enforcement.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "password"], // Exact backend route for attaching a password to the draft.
            method: "POST", // Password attachment mutates draft state and must be POST.
            body: requestBody, // Encode request DTO.
            requiresAuthorization: false, // Draft signup is still unauthenticated.
            responseType: SignupPasswordResponseDTO.self, // Backend returns the next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/password." // Helps catch contract drift early.
        )
    }

    // MARK: - Signup Verify Code

    func confirmSignupVerification(
        _ request: SignupVerifyCodeDTO
    ) async throws -> SignupVerifyCodeResponseDTO {

        let sanitizedCode = request.code.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental whitespace from pasted OTP values.
        let sanitizedType = sanitizeVerificationType(request.type) // Normalize channel so only supported values leave the client.

        guard sanitizedCode.isEmpty == false else { // Reject empty signup verification codes before network activity.
            throw APIClientError.invalidInput(reason: "Verification code is required.") // Typed invalid-input error keeps UI logic deterministic.
        }

        guard sanitizedType.isEmpty == false else { // Reject invalid channel types before network activity.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error catches invalid client state.
        }

        let requestBody = SignupVerifyCodeDTO(
            draftId: request.draftId, // Draft identity created during signup start.
            code: sanitizedCode, // Sanitized OTP candidate.
            type: sanitizedType // Normalized email/phone channel.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "verify"], // Exact backend route for draft-bound identifier verification.
            method: "POST", // Verification mutates draft state and must be POST.
            body: requestBody, // Encode request DTO.
            requiresAuthorization: false, // Signup verification occurs before auth session exists.
            responseType: SignupVerifyCodeResponseDTO.self, // Backend returns continuation metadata instead of a session.
            decodingFailureReason: "Unexpected response format from /auth/signup/verify." // Helps catch contract drift quickly.
        )
    }
    // MARK: - Signup Resend Verification Code

    func resendSignupVerificationCode(
        _ request: SignupResendCodeRequestDTO
    ) async throws -> SignupResendCodeResponseDTO {

        let sanitizedType = sanitizeVerificationType(request.type) // Normalize the resend channel so only supported values leave the client.

        guard sanitizedType.isEmpty == false else { // Reject invalid resend channel before making a network call.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error keeps presenter/interactor behavior deterministic.
        }

        let requestBody = SignupResendCodeRequestDTO(
            draftId: request.draftId, // Preserve authoritative draft identity so backend refreshes the correct challenge bucket.
            type: sanitizedType // Send normalized email/phone channel.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "resend"], // Exact backend route for draft-bound verification resend.
            method: "POST", // Resend causes side effects and must be POST.
            body: requestBody, // Encode resend request DTO as JSON.
            requiresAuthorization: false, // Signup resend occurs before an authenticated session exists.
            responseType: SignupResendCodeResponseDTO.self, // Backend returns authoritative resend timing metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/resend." // Helps catch DTO drift quickly.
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

        if let success = try? decoder.decode(responseType, from: data) { // Use the shared decoder so date handling stays consistent across all responses.
            return success // Return the typed decoded payload so the caller can continue auth flow deterministically.
        }

        if let failure = try? decoder.decode(ServerErrorDTO.self, from: data) { // Use the shared decoder so error-envelope decoding follows the same JSON rules.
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

            guard let token = tokenStore.read() else { // Missing token means the client is not in a valid authenticated state for this endpoint.
                throw APIClientError.unauthorized(reason: "Missing authentication token.") // Typed unauthorized error keeps caller behavior predictable.
            }

            let sanitizedToken = token.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines) // Defensive trim avoids malformed Authorization headers.

            guard sanitizedToken.isEmpty == false else { // Refuse to build an authorized request without a usable token because that would guarantee server rejection.
                throw APIClientError.unauthorized(reason: "Missing authentication token.") // Typed unauthorized error keeps caller behavior predictable.
            }

            request.setValue("Bearer \(sanitizedToken)", forHTTPHeaderField: "Authorization") // Attach bearer token in the standard header form for authenticated endpoints.
        }

        if let body { // Only encode a request body when a body payload was actually provided.
            request.httpBody = try encoder.encode(body) // Use the shared encoder so outbound dates like birthday are encoded as ISO-8601 strings instead of numeric timestamps.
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
        if let failure = try? decoder.decode(ServerErrorDTO.self, from: data) { // Use the shared decoder so error-envelope decoding follows the same JSON rules.
            return failure.reason // Surface the backend-provided human-readable reason because it is usually the most specific safe message.
        }

        return "Server error." // Fall back to a generic message when the backend body is absent or not decodable.
    }

    func sanitizeUsername(_ raw: String) -> String { // Username sanitation must match your lowercase-username policy and remove invisible edge cases.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so pasted usernames behave predictably.
        let lowered = trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Enforce lowercase using a stable locale so case mapping stays deterministic.
        let removedZeroWidth = lowered // Start from lowered text because downstream logic depends on normalized usernames.
            .replacingOccurrences(of: "\u{200B}", with: "") // Remove zero-width space because it can silently break username equality.
            .replacingOccurrences(of: "\u{200C}", with: "") // Remove zero-width non-joiner because it can create deceptive usernames.
            .replacingOccurrences(of: "\u{200D}", with: "") // Remove zero-width joiner because it can create deceptive usernames.
            .replacingOccurrences(of: "\u{FEFF}", with: "") // Remove byte-order-mark style invisible character because it can break matching.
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

    func sanitizeEmail(_ raw: String?) -> String? { // Email sanitation must align with backend comparisons so uniqueness checks are deterministic.
        guard let raw else { return nil } // Preserve nil when no email was supplied because the selected signup method decides validity.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted emails.
        guard trimmed.isEmpty == false else { return nil } // Collapse empty strings to nil for one consistent "missing" state.
        let lowered = trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale for deterministic comparison.
        return lowered // Return normalized email for outbound transport.
    }

    func sanitizePhone(_ raw: String?) -> String? { // Phone sanitation should align with backend normalization to avoid mismatched identifier checks.
        guard let raw else { return nil } // Preserve nil when no phone was supplied because the selected signup method decides validity.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted numbers.
        guard trimmed.isEmpty == false else { return nil } // Collapse empty strings to nil for one consistent "missing" state.
        let filtered = trimmed.filter { character in // Keep only characters currently allowed by the server-side normalization policy.
            character.isNumber || character == "+" // Preserve digits and plus sign to support simple normalized phone values.
        }
        guard filtered.isEmpty == false else { return nil } // Reject values that become empty after normalization because they contain no usable phone data.
        return filtered // Return normalized phone for outbound transport.
    }
    
}
*/
