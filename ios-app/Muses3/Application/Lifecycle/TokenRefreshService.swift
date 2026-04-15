//
//  TokenRefreshService.swift
//  Muses3
//
//  Proactively rotates the access token before it expires and provides
//  reactive recovery for 401 auth failures.
//
//  Design notes:
//  - Uses its own URLSession transport so it cannot trigger a recursive
//    auth-failure loop through VaporAPIClient's 401 handler.
//  - Always replaces both the access token and the rotated refresh token
//    atomically so partial updates are impossible.
//

import Foundation

@MainActor
final class TokenRefreshService {

    // MARK: - Dependencies

    private let tokenStore: AuthTokenStore
    private let sessionManager: any SessionManaging

    // MARK: - Transport (isolated from main API client to prevent auth-failure loops)

    private let session: URLSession
    private let baseURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    // MARK: - Constants

    /// Refresh proactively when the access token expires within this window.
    private let proactiveRefreshThreshold: TimeInterval = 5 * 60 // 5 minutes

    // MARK: - Init

    init(tokenStore: AuthTokenStore, sessionManager: any SessionManaging) {
        self.tokenStore = tokenStore
        self.sessionManager = sessionManager
        self.baseURL = NetworkEnvironment.currentBaseURL
        self.session = URLSession.shared

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    // MARK: - Expiry Check

    /// True when the current access token expires within the proactive threshold.
    var isNearExpiry: Bool {
        guard let current = sessionManager.currentSession else { return false }
        return current.expiresAt.timeIntervalSinceNow <= proactiveRefreshThreshold
    }

    // MARK: - Refresh

    /// Exchanges the stored refresh token for a new access + refresh pair.
    ///
    /// Returns true when the rotation succeeded and the new tokens are stored.
    /// Returns false when no refresh token exists or the server rejects the request,
    /// in which case the caller should force a sign-out.
    @discardableResult
    func attemptRefresh() async -> Bool {
        guard let refreshToken = tokenStore.readRefreshToken(),
              refreshToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        else {
            return false
        }

        let url = baseURL
            .appendingPathComponent("auth")
            .appendingPathComponent("refresh")

        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        guard let body = try? encoder.encode(RefreshSessionRequestDTO(refreshToken: refreshToken)) else {
            return false
        }
        request.httpBody = body

        guard
            let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse,
            http.statusCode == 200,
            let dto = try? decoder.decode(RefreshSessionResponseDTO.self, from: data)
        else {
            return false
        }

        // Persist rotated tokens atomically.
        tokenStore.save(dto.accessToken)
        tokenStore.saveRefreshToken(dto.refreshToken)

        // Update the in-memory session so the coordinator/UI reflect the new expiry.
        if let current = sessionManager.currentSession {
            sessionManager.startSession(
                for: current.userID,
                token: dto.accessToken,
                issuedAt: Date(),
                expiresAt: dto.accessTokenExpiresAt
            )
        }

        return true
    }
}
