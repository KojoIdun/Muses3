import Foundation // Needed for URL, URLRequest, URLSession, JSONEncoder/Decoder, and Data.

final class VaporAPIClient: APIClient { // Conforms to APIClient so VIPER modules can depend on abstraction instead of a concrete transport type.

    // MARK: - Dependencies

    private let session: URLSession // Injected so tests can replace networking and so we avoid hidden global dependencies.
    private let baseURL: URL // Base server URL so endpoints can be built safely without scattered strings.
    private let tokenStore: AuthTokenStore // Token store remains injected because authenticated networking will depend on it later.

    // MARK: - Init

    init( // Dedicated init allows assembly to inject config later for local/dev/prod environments.
        session: URLSession = .shared, // Shared session is fine for runtime; tests can inject a custom session.
        baseURL: URL = URL(string: "http://localhost:8080")!, // Default local dev server URL.
        tokenStore: AuthTokenStore // Injected token storage keeps this client decoupled from global state.
    ) {
        self.session = session // Store the URLSession because every request depends on it.
        self.baseURL = baseURL // Store the base URL because every endpoint is built from it.
        self.tokenStore = tokenStore // Store the token store because later authenticated calls will depend on it.
    }

    // MARK: - Login

    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO { // Real login call to Vapor.

        let sanitizedUsername = sanitizeUsername(request.username) // Sanitize username defensively even if upstream validation already exists.
        let sanitizedPassword = sanitizePassword(request.password) // Trim only surrounding whitespace from password to preserve intentional internal characters.

        guard !sanitizedUsername.isEmpty else { // Reject empty username early to avoid useless network calls.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed client-side error improves presenter UX handling.
        }

        guard !sanitizedPassword.isEmpty else { // Reject empty password early to avoid useless network calls.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed client-side error improves presenter UX handling.
        }

        let url = baseURL // Start from the configured base URL so the endpoint is built safely.
            .appendingPathComponent("auth") // Add the auth path segment safely.
            .appendingPathComponent("login") // Add the login path segment safely.

        var urlRequest = URLRequest(url: url) // Create the request object that will carry method, headers, and body.
        urlRequest.httpMethod = "POST" // Backend expects POST for login because login changes server-side auth state.
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type") // Tell Vapor that the body is JSON.

        let sanitizedDTO = LoginRequestDTO( // Rebuild the DTO using sanitized inputs so the actual payload is normalized.
            username: sanitizedUsername, // Send the normalized lowercase username expected by the backend.
            password: sanitizedPassword // Send the minimally sanitized password exactly once across the network boundary.
        )

        urlRequest.httpBody = try JSONEncoder().encode(sanitizedDTO) // Encode the payload into JSON so Vapor can decode it.

        let (data, response) = try await session.data(for: urlRequest) // Execute the request asynchronously so UI work never blocks.

        guard let http = response as? HTTPURLResponse else { // Ensure the transport returned an actual HTTP response.
            throw APIClientError.transport(reason: "Non-HTTP response.") // Typed transport error keeps failure handling predictable.
        }

        if !(200...299).contains(http.statusCode) { // Any non-success code should be surfaced as a backend failure.
            let reason = decodeServerReason(from: data) // Attempt to decode the backend-provided error reason.
            throw APIClientError.server(statusCode: http.statusCode, reason: reason) // Bubble up a typed server error for presenter handling.
        }

        if let success = try? JSONDecoder().decode(LoginResponseDTO.self, from: data) { // Decode the expected success response shape.
            return success // Return the decoded DTO so the interactor can decide between session start and verification routing.
        }

        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) { // Decode a defensive fallback server error shape even on success status.
            throw APIClientError.server(statusCode: http.statusCode, reason: failure.reason) // Convert it into a typed server error.
        }

        throw APIClientError.decoding(reason: "Unexpected response format from /auth/login.") // Force contract mismatches to fail loudly instead of silently.
    }

    // MARK: - Verify Code

    func confirmVerification( // Channel-aware verify call is required now that auth may continue through email or phone.
        userID: UUID, // The user attempting to complete verification.
        code: String, // The raw code entered by the user.
        type: String // The verification channel expected by the backend, such as "email" or "phone".
    ) async throws -> LoginResponseDTO {

        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines) // Trim surrounding whitespace so pasted codes behave predictably.
        let sanitizedType = sanitizeVerificationType(type) // Normalize the channel string at the networking boundary.

        guard !sanitizedCode.isEmpty else { // Reject empty codes early to avoid a useless network call.
            throw APIClientError.invalidInput(reason: "Verification code is required.") // Typed error improves presenter UX handling.
        }

        guard !sanitizedType.isEmpty else { // Reject missing channel types because the backend cannot verify without knowing the channel bucket.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed error protects against invalid client state.
        }

        let url = baseURL // Start from the configured base URL so the endpoint is built safely.
            .appendingPathComponent("auth") // Add the auth path segment safely.
            .appendingPathComponent("verify") // Add the verify path segment safely.

        var request = URLRequest(url: url) // Construct the request object that will be sent to the backend.
        request.httpMethod = "POST" // Verification is a POST because it mutates auth state and can create a session.
        request.setValue("application/json", forHTTPHeaderField: "Content-Type") // Tell Vapor that the body is JSON.

        let body = VerifyCodeDTO( // Build the request DTO expected by the backend.
            userId: userID, // Include the user whose verification record should be checked.
            code: sanitizedCode, // Include the sanitized OTP value entered by the user.
            type: sanitizedType // Include the channel so the backend checks the correct verification bucket.
        )

        request.httpBody = try JSONEncoder().encode(body) // Encode the DTO as JSON for the outbound request body.

        let (data, response) = try await session.data(for: request) // Perform the request asynchronously so the UI remains responsive.

        guard let http = response as? HTTPURLResponse else { // Ensure the transport returned an actual HTTP response.
            throw APIClientError.transport(reason: "Non-HTTP response.") // Typed transport error keeps failure handling consistent.
        }

        if !(200...299).contains(http.statusCode) { // Any non-success code should be surfaced as a backend failure.
            let reason = decodeServerReason(from: data) // Attempt to decode the backend-provided reason for better UX.
            throw APIClientError.server(statusCode: http.statusCode, reason: reason) // Bubble up a typed server error for presenter handling.
        }

        if let success = try? JSONDecoder().decode(LoginResponseDTO.self, from: data) { // Decode the expected success response shape.
            return success // Return the decoded DTO so the interactor can start a session on success.
        }

        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) { // Defensive fallback decode in case backend shape changes.
            throw APIClientError.server(statusCode: http.statusCode, reason: failure.reason) // Convert backend failure into a typed error.
        }

        throw APIClientError.decoding(reason: "Unexpected response format from /auth/verify.") // Fail loudly if the client/server contract drifted.
    }

    // MARK: - Resend Verification

    func resendVerification( // Channel-aware resend call is required now that auth may continue through email or phone.
        userID: UUID, // The user requesting a new verification code.
        type: String // The verification channel expected by the backend, such as "email" or "phone".
    ) async throws {

        let sanitizedType = sanitizeVerificationType(type) // Normalize the verification channel at the networking boundary.

        guard !sanitizedType.isEmpty else { // Reject missing channel types because resend behavior depends on channel selection.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed error protects against invalid client state.
        }

        let url = baseURL // Start from the configured base URL so the endpoint is built safely.
            .appendingPathComponent("auth") // Add the auth path segment safely.
            .appendingPathComponent("resend") // Add the resend path segment safely.

        var request = URLRequest(url: url) // Construct the request object that will be sent to the backend.
        request.httpMethod = "POST" // Resend is a POST because it causes server state change and delivery side effects.
        request.setValue("application/json", forHTTPHeaderField: "Content-Type") // Tell Vapor that the body is JSON.

        let body = ResendVerificationDTO( // Build the request DTO that exactly matches the backend expectation.
            userId: userID, // Include the user requesting the resend.
            type: sanitizedType // Include the channel so the backend resends the correct verification bucket.
        )

        request.httpBody = try JSONEncoder().encode(body) // Encode the DTO into JSON for the request body.

        let (data, response) = try await session.data(for: request) // Perform the request asynchronously so the UI remains responsive.

        guard let http = response as? HTTPURLResponse else { // Ensure the transport returned an actual HTTP response.
            throw APIClientError.transport(reason: "Non-HTTP response.") // Typed transport error keeps failure handling consistent.
        }

        if !(200...299).contains(http.statusCode) { // Any non-success code should be surfaced as a backend failure.
            let reason = decodeServerReason(from: data) // Attempt to decode the backend-provided reason for better UX.
            throw APIClientError.server(statusCode: http.statusCode, reason: reason) // Bubble up a typed server error for presenter handling.
        }
    }
}

// MARK: - Private Helpers

private extension VaporAPIClient { // Private helpers keep the public API surface small and focused.

    struct ServerErrorDTO: Decodable { // Matches the backend error JSON shape used for auth failures.
        let error: Bool // Indicates that the payload represents an error response.
        let reason: String // Human-readable backend failure reason.
    }

    func decodeServerReason(from data: Data) -> String { // Centralizes server-error decoding so request methods stay small and consistent.
        if let failure = try? JSONDecoder().decode(ServerErrorDTO.self, from: data) { // Attempt to decode the known backend error shape.
            return failure.reason // Prefer the backend-provided message because it is more specific than a generic fallback.
        }
        return "Server error." // Safe fallback when the backend body is absent or not parseable.
    }

    func sanitizeUsername(_ raw: String) -> String { // Sanitizes username at the networking boundary to prevent subtle mismatches.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove surrounding whitespace so copied usernames behave predictably.
        let folded = trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")) // Use stable locale-aware folding.
        let lowered = folded.lowercased(with: Locale(identifier: "en_US_POSIX")) // Enforce lowercase in a stable locale-safe way.
        let removedZeroWidth = lowered.replacingOccurrences(of: "\u{200B}", with: "") // Remove zero-width spaces explicitly to prevent invisible input bugs.
        return removedZeroWidth // Return the sanitized username string that will be sent to the backend.
    }

    func sanitizePassword(_ raw: String) -> String { // Password sanitization must remain minimal to avoid breaking legitimate passwords.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental copy/paste whitespace around the outside only.
        return trimmed // Preserve case and internal spacing because those can be meaningful for passwords.
    }

    func sanitizeVerificationType(_ raw: String) -> String { // Sanitizes verification type at the networking boundary so the server receives stable channel identifiers.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove surrounding whitespace so copied or constructed values behave predictably.
        let lowered = trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize the channel string into a stable lowercase form.
        return lowered // Return the normalized verification type string.
    }
}

// MARK: - APIClientError

enum APIClientError: Error, Sendable, Equatable { // Typed errors make presenter mapping cleaner and more deterministic.
    case invalidInput(reason: String) // Client-side invalid input before the network call.
    case transport(reason: String) // Networking or non-HTTP response problems.
    case server(statusCode: Int, reason: String) // Backend failure with surfaced reason.
    case decoding(reason: String) // Contract mismatch between app and server.
}
