//
//  VaporAPIClient+Logout.swift
//  Muses3
//
//  Fires POST /auth/logout using an explicit bearer token.
//
//  This deliberately does NOT read from the Keychain token store so that:
//  - Logout can be called after the local session has been cleared.
//  - Pending offline revocations can be replayed on next launch using the
//    token captured before the Keychain was wiped.
//

import Foundation

extension VaporAPIClient {

    func logout(bearerToken: String) async throws {
        let sanitized = bearerToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard sanitized.isEmpty == false else {
            return // Nothing to revoke — token was already empty.
        }

        let url = ["auth", "logout"].reduce(baseURL) { $0.appendingPathComponent($1) }

        var urlRequest = URLRequest(url: url, timeoutInterval: requestTimeout)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        urlRequest.setValue("Bearer \(sanitized)", forHTTPHeaderField: "Authorization")
        // Vapor's logout handler does not decode a request body, but we send
        // an empty JSON object to satisfy any strict Content-Type handling.
        urlRequest.httpBody = "{}".data(using: .utf8)

        let (_, response) = try await session.data(for: urlRequest)

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.transport(reason: "Invalid response from logout endpoint.")
        }

        // 401 means the token was already expired/revoked server-side — treat
        // as success since the session is gone either way.
        guard (200...299).contains(http.statusCode) || http.statusCode == 401 else {
            throw APIClientError.server(statusCode: http.statusCode, reason: "Logout revocation failed.")
        }
    }
}
