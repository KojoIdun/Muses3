//
//  VaporAPIClient+PrivatePipeline.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//
//  Shared private networking pipeline used by the concrete Vapor transport client.
//
//  This file exists so:
//  - endpoint-specific files can stay small,
//  - request building and response handling stay centralized,
//  - VaporAPIClient.swift can shrink down to stored properties plus init.
//
//  Important:
//  - this file does not introduce a new client type,
//  - this file extends the existing VaporAPIClient type,
//  - these helpers are private so higher layers cannot bypass typed endpoint methods.
//

import Foundation // Needed for URLRequest, HTTPURLResponse, JSON encoding/decoding, and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so shared transport helpers stay available across endpoint-family files.

    // MARK: - Shared Error Payload

    private struct ServerErrorDTO: Decodable { // Minimal backend error payload used to surface server-provided safe reason strings.
        let error: Bool? // Defensive optional supports backend responses that include the standard Vapor error flag.
        let reason: String? // Human-readable server reason is preferred when available so UI can show actionable failures.
    }

    // MARK: - Shared Request Pipeline

    func sendJSONRequest<RequestBody: Encodable, ResponseBody: Decodable>(
        pathComponents: [String], // URL path segments appended to the configured base URL.
        method: String, // HTTP verb such as POST used for the outbound request.
        body: RequestBody, // Strongly typed request DTO that will be JSON-encoded into the request body.
        requiresAuthorization: Bool, // Controls whether a bearer token should be attached when one is available.
        responseType: ResponseBody.Type, // Concrete decodable response DTO expected from the backend.
        decodingFailureReason: String // Caller-provided message used when the server payload shape does not match the expected DTO.
    ) async throws -> ResponseBody { // Executes a typed JSON request and decodes a typed JSON response.

        let request = try makeRequest(
            pathComponents: pathComponents, // Preserve the endpoint path exactly as defined by the caller.
            method: method, // Preserve the HTTP verb exactly as defined by the caller.
            body: body, // Preserve the typed outbound DTO so the encoder can produce the JSON payload.
            requiresAuthorization: requiresAuthorization // Preserve authorization requirements so auth header behavior stays deterministic.
        )

        let data = try await perform(request) // Execute the fully built request and return only successful response data for decoding.

        do { // Wrap decode so DTO drift becomes a typed client error rather than an uncaught low-level failure.
            return try decoder.decode(ResponseBody.self, from: data) // Decode the response into the concrete typed DTO requested by the caller.
        } catch { // Decoding mismatches should become typed client errors so higher layers can surface a safe message.
            throw APIClientError.decoding(reason: decodingFailureReason) // Convert raw decoding failure into a deterministic client error.
        }
    }

    func sendEmptySuccessRequest<RequestBody: Encodable>(
        pathComponents: [String], // URL path segments appended to the configured base URL.
        method: String, // HTTP verb such as POST used for the outbound request.
        body: RequestBody, // Strongly typed request DTO that will be JSON-encoded into the request body.
        requiresAuthorization: Bool // Controls whether a bearer token should be attached when one is available.
    ) async throws { // Executes a typed JSON request where success is represented by status code rather than a response DTO body.

        let request = try makeRequest(
            pathComponents: pathComponents, // Preserve the endpoint path exactly as defined by the caller.
            method: method, // Preserve the HTTP verb exactly as defined by the caller.
            body: body, // Preserve the typed outbound DTO so the encoder can produce the JSON payload.
            requiresAuthorization: requiresAuthorization // Preserve authorization requirements so auth header behavior stays deterministic.
        )

        _ = try await perform(request) // Successful completion is enough here because the caller does not expect a response DTO body.
    }

    private func makeRequest<RequestBody: Encodable>(
        pathComponents: [String], // URL path segments appended to the configured base URL.
        method: String, // HTTP verb such as POST used for the outbound request.
        body: RequestBody, // Strongly typed request DTO that will be JSON-encoded into the request body.
        requiresAuthorization: Bool // Controls whether a bearer token should be attached when one is available.
    ) throws -> URLRequest { // Builds a fully configured URLRequest from typed inputs.

        let url = try buildURL(pathComponents: pathComponents) // Resolve the full endpoint URL before any request mutation happens.
        var request = URLRequest(url: url, timeoutInterval: requestTimeout) // Start with the resolved URL and shared timeout policy.
        request.httpMethod = method // Set the caller-provided HTTP verb so the backend receives the intended action semantics.
        request.setValue("application/json", forHTTPHeaderField: "Content-Type") // All current auth endpoints send JSON request bodies.
        request.setValue("application/json", forHTTPHeaderField: "Accept") // All current auth endpoints expect JSON responses from the backend.

        if requiresAuthorization { // Authorization should only be added for endpoints that require an authenticated session.
            if let token = tokenStore.read(), token.isEmpty == false { // Attach bearer token only when a non-empty persisted token exists.
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") // Standard bearer token header lets the backend authenticate the request.
            } else { // Missing token for an authorized request should fail deterministically rather than going out malformed.
                throw APIClientError.unauthorized(reason: "Missing authentication token.") // Typed unauthorized error keeps higher-layer recovery predictable.
            }
        }

        do { // Wrap encoding so invalid request DTO payloads become typed client errors.
            request.httpBody = try encoder.encode(body) // Encode the typed request DTO into the JSON body expected by the backend.
        } catch { // Encoding failures should surface as typed invalid-input errors because the outbound payload could not be constructed.
            throw APIClientError.invalidInput(reason: "Unable to encode request body.") // Deterministic typed error keeps higher-layer recovery predictable.
        }

        return request // Return the fully constructed request for execution by the shared transport layer.
    }

    private func buildURL(
        pathComponents: [String] // URL path segments appended to the configured base URL.
    ) throws -> URL { // Constructs a valid endpoint URL from the shared base URL plus caller-provided path segments.

        let sanitizedComponents = pathComponents.map { component in // Normalize each path component defensively before appending it to the base URL.
            component.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so endpoint construction stays deterministic.
        }

        guard sanitizedComponents.allSatisfy({ $0.isEmpty == false }) else { // Empty path segments should never be allowed because they can silently corrupt URL shape.
            throw APIClientError.invalidInput(reason: "Invalid request path.") // Typed invalid-input error keeps malformed endpoint construction deterministic.
        }

        return sanitizedComponents.reduce(baseURL) { partialURL, component in // Append each path component in order so endpoint routing remains explicit and testable.
            partialURL.appendingPathComponent(component) // Use URL-safe path appending rather than string concatenation to avoid malformed URLs.
        }
    }

    private func perform(
        _ request: URLRequest // Fully built request ready for transport execution.
    ) async throws -> Data { // Executes the request, validates status code, and returns successful response data.

        do { // Wrap URLSession transport so low-level networking failures become typed client errors.
            let (data, response) = try await session.data(for: request) // Execute the network request and capture both raw bytes and response metadata.

            guard let httpResponse = response as? HTTPURLResponse else { // All current API flows expect HTTP responses from the backend.
                throw APIClientError.transport(reason: "Invalid server response.") // Typed transport error keeps higher-layer recovery predictable.
            }

            switch httpResponse.statusCode { // Convert HTTP status codes into typed client outcomes.
            case 200...299:
                return data // Successful status codes return raw data for caller-specific decoding or empty-body success handling.

            case 400:
                throw APIClientError.invalidInput(reason: decodeServerReason(from: data) ?? "Invalid request.") // Client-boundary request failure should surface as typed invalid input.

            case 401:
                throw APIClientError.unauthorized(reason: decodeServerReason(from: data) ?? "Unauthorized.") // Authorization failure should surface as a typed unauthorized error.

            default:
                throw APIClientError.server(
                    statusCode: httpResponse.statusCode, // Preserve the concrete HTTP status so higher layers can branch when needed.
                    reason: decodeServerReason(from: data) ?? "Server error." // Prefer the backend-provided safe reason when available.
                )
            }
        } catch let clientError as APIClientError { // Preserve already-typed client errors without wrapping them again.
            throw clientError // Re-throw typed errors unchanged so upstream mapping stays stable.
        } catch { // Any remaining transport-layer failure should become a typed transport error.
            throw APIClientError.transport(reason: "Network request failed.") // Deterministic transport error keeps higher-layer recovery predictable.
        }
    }

    private func decodeServerReason(
        from data: Data // Raw server response body returned for an error status code.
    ) -> String? { // Attempts to decode a safe human-readable backend reason from the standard Vapor error payload shape.

        guard data.isEmpty == false else { return nil } // Empty error bodies cannot provide a useful server reason.
        return try? decoder.decode(ServerErrorDTO.self, from: data).reason // Decode and return only the optional reason field when the payload matches expectation.
    }

    // MARK: - Shared Input Sanitization

    func sanitizeUsername(
        _ rawValue: String // Raw username value received from higher layers.
    ) -> String { // Normalizes username input before transport so client and server compare the same canonical representation.
        rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so pasted usernames behave predictably.
            .lowercased() // Lowercase username so availability and uniqueness checks remain deterministic across the stack.
    }

    func sanitizePassword(
        _ rawValue: String // Raw password value received from higher layers.
    ) -> String { // Performs minimal password sanitization so the server remains the source of truth for password policy.
        rawValue.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace while preserving the actual password body.
    }

    func sanitizeVerificationType(
        _ rawValue: String // Raw verification channel value such as email or phone.
    ) -> String { // Normalizes verification type before transport so the backend receives a canonical value.
        rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so picker-derived values behave predictably.
            .lowercased() // Lowercase verification type so comparisons remain deterministic.
    }

    func sanitizeEmail(
        _ rawValue: String // Raw email value received from higher layers.
    ) -> String { // Normalizes email before transport so backend uniqueness and lookup checks receive a canonical value.
        rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so pasted emails behave predictably.
            .lowercased() // Lowercase email so comparisons remain deterministic across the stack.
    }

    func sanitizePhone(
        _ rawValue: String // Raw phone value received from higher layers.
    ) -> String { // Normalizes phone before transport so backend receives a digits-only payload.
        rawValue.filter(\.isNumber) // Keep digits only so formatting characters never cross the transport boundary.
    }
}
