import Foundation

@MainActor
final class TokenRefreshService {
    private let tokenStore: AuthTokenStore
    private let sessionManager: any SessionManaging
    private let session: URLSession
    private let baseURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let proactiveRefreshThreshold: TimeInterval = 5 * 60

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

    var isNearExpiry: Bool {
        guard let current = sessionManager.currentSession else { return false }
        return current.expiresAt.timeIntervalSinceNow <= proactiveRefreshThreshold
    }

    @discardableResult
    func attemptRefresh(fallbackUserID: UserID? = nil) async -> Bool {
        guard let refreshToken = tokenStore.readRefreshToken(),
              refreshToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        else { return false }

        let url = baseURL.appendingPathComponent("auth").appendingPathComponent("refresh")
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let body = try? encoder.encode(RefreshSessionRequestDTO(refreshToken: refreshToken)) else { return false }
        request.httpBody = body

        guard
            let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse,
            http.statusCode == 200,
            let dto = try? decoder.decode(RefreshSessionResponseDTO.self, from: data)
        else { return false }

        let targetUserID = sessionManager.currentSession?.userID ?? fallbackUserID
        guard let targetUserID else { return false }

        tokenStore.save(dto.accessToken)
        tokenStore.saveRefreshToken(dto.refreshToken)
        sessionManager.startSession(for: targetUserID, token: dto.accessToken, issuedAt: Date(), expiresAt: dto.accessTokenExpiresAt)
        return true
    }
}
