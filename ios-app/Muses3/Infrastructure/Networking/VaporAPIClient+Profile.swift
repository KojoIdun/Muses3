//
//  VaporAPIClient+Profile.swift
//  Muses3
//
//  Extends VaporAPIClient to conform to ProfileAPIClient.
//  Groups profile-specific transport in one extension so the main
//  client file stays small and endpoint families stay cohesive.
//
//  Design notes:
//  - Uses a manual GET request (no body) rather than sendJSONRequest because
//    sendJSONRequest always serialises a body, which is inappropriate for GET.
//  - Follows the same correlation-aware telemetry pattern as auth extensions.
//  - Authorization failure delegates to the shared recovery gate to avoid
//    duplicate forced-logout triggers.
//

import Foundation

extension VaporAPIClient: ProfileAPIClient {

    // MARK: - Owner Profile

    func fetchOwnerProfile(userID: UserID) async throws -> ProfileOwnerResponseDTO {
        let pathComponents = ["profiles", userID.stringValue, "owner"]
        let url = pathComponents.reduce(baseURL) { $0.appendingPathComponent($1) }

        var request = URLRequest(url: url, timeoutInterval: requestTimeout)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        // Attach bearer token — owner endpoint always requires auth.
        guard let token = tokenStore.read(), token.isEmpty == false else {
            throw APIClientError.unauthorized(reason: "Missing authentication token for profile fetch.")
                .asAppError(correlation: .requestScoped())
        }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        // Emit request-start audit.
        let correlation = CorrelationContext.requestScoped()
        let started = Date()
        let endpointName = pathComponents.joined(separator: "/")
        await telemetry.track(
            ObservabilityCatalog.Network.requestStarted,
            type: .performance,
            featureArea: .profilesSocialGraph,
            correlation: correlation,
            metadata: ["endpoint": endpointName, "method": "GET"],
            outcome: "started"
        )

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            let appError = APIClientError.transport(reason: "Network request failed for profile fetch.")
                .asAppError(correlation: correlation)
            await telemetry.track(
                ObservabilityCatalog.Network.requestCompleted,
                type: .performance,
                featureArea: .profilesSocialGraph,
                severity: appError.severity,
                correlation: correlation,
                metadata: ["endpoint": endpointName, "result": "transport_failed",
                           "duration_ms": elapsed(since: started)],
                outcome: "failure"
            )
            throw appError
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.transport(reason: "Invalid server response for profile fetch.")
                .asAppError(correlation: correlation)
        }

        let durationMs = elapsed(since: started)

        switch http.statusCode {
        case 200...299:
            await telemetry.track(
                ObservabilityCatalog.Network.requestCompleted,
                type: .performance,
                featureArea: .profilesSocialGraph,
                correlation: correlation,
                metadata: ["endpoint": endpointName, "status": String(http.statusCode),
                           "duration_ms": durationMs],
                outcome: "success"
            )
        case 401:
            let reason = profileServerReason(from: data) ?? "Unauthorized."
            let recovered = await handleAuthorizationFailure(reason: reason)
            if recovered, let freshToken = tokenStore.read(), freshToken.isEmpty == false {
                var retryRequest = request
                retryRequest.setValue("Bearer \(freshToken)", forHTTPHeaderField: "Authorization")
                if let (retryData, retryResponse) = try? await session.data(for: retryRequest),
                   let retryHTTP = retryResponse as? HTTPURLResponse,
                   (200...299).contains(retryHTTP.statusCode),
                   let retryDTO = try? decoder.decode(ProfileOwnerResponseDTO.self, from: retryData) {
                    return retryDTO
                }
            }
            let appError401 = APIClientError.unauthorized(reason: reason).asAppError(correlation: correlation)
            await telemetry.track(
                ObservabilityCatalog.Network.requestCompleted,
                type: .performance,
                featureArea: .profilesSocialGraph,
                severity: appError401.severity,
                correlation: correlation,
                metadata: ["endpoint": endpointName, "status": String(http.statusCode),
                           "duration_ms": durationMs],
                outcome: "unauthorized"
            )
            throw appError401
        case 403:
            let reason = profileServerReason(from: data) ?? "Access denied."
            await handleAuthorizationFailure(reason: reason)
            let appError403 = APIClientError.unauthorized(reason: reason).asAppError(correlation: correlation)
            await telemetry.track(
                ObservabilityCatalog.Network.requestCompleted,
                type: .performance,
                featureArea: .profilesSocialGraph,
                severity: appError403.severity,
                correlation: correlation,
                metadata: ["endpoint": endpointName, "status": String(http.statusCode),
                           "duration_ms": durationMs],
                outcome: "unauthorized"
            )
            throw appError403
        case 404:
            let reason = profileServerReason(from: data) ?? "Profile not found."
            throw APIClientError.invalidInput(reason: reason).asAppError(correlation: correlation)
        case 429:
            let reason = profileServerReason(from: data) ?? "Too many requests. Please wait and try again."
            throw APIClientError.invalidInput(reason: reason).asAppError(correlation: correlation)
        default:
            let reason = profileServerReason(from: data) ?? "Server error fetching profile."
            throw APIClientError.server(statusCode: http.statusCode, reason: reason)
                .asAppError(correlation: correlation)
        }

        do {
            return try decoder.decode(ProfileOwnerResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding(reason: "Unexpected response format from /profiles/{id}/owner.")
                .asAppError(correlation: correlation)
        }
    }

    // MARK: - Helpers

    private func elapsed(since start: Date) -> String {
        String(format: "%.2f", Date().timeIntervalSince(start) * 1000)
    }

    private func profileServerReason(from data: Data) -> String? {
        guard data.isEmpty == false else { return nil }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        for key in ["reason", "message", "error_description", "detail"] {
            if let value = obj[key] as? String {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty == false { return trimmed }
            }
        }
        return nil
    }
}
