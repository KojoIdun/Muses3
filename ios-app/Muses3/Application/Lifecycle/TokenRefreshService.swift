import Foundation
import Combine

@MainActor
final class TokenRefreshService {
    private let tokenStore: AuthTokenStore
    private let sessionManager: any SessionManaging
    private let session: URLSession
    private let baseURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let proactiveRefreshThreshold: TimeInterval = 5 * 60
    private let scheduledRefreshBuffer: TimeInterval = 2 * 60
    private var scheduledRefreshTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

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
        observeSessionForScheduling()
    }

    var isNearExpiry: Bool {
        guard let current = sessionManager.currentSession else { return false }
        return current.expiresAt.timeIntervalSinceNow <= proactiveRefreshThreshold
    }

    // Retries up to 3 times with exponential backoff before giving up.
    @discardableResult
    func attemptRefresh(fallbackUserID: UserID? = nil) async -> Bool {
        for attempt in 1...3 {
            if await performRefreshAttempt(fallbackUserID: fallbackUserID) { return true }
            guard attempt < 3 else { break }
            try? await Task.sleep(for: .seconds(Double(attempt) * 2))
        }
        return false
    }

    private func performRefreshAttempt(fallbackUserID: UserID? = nil) async -> Bool {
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

    private func observeSessionForScheduling() {
        sessionManager.sessionPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] session in
                guard let self else { return }
                self.scheduledRefreshTask?.cancel()
                guard let session else { return }
                self.scheduleProactiveRefresh(for: session)
            }
            .store(in: &cancellables)
    }

    private func scheduleProactiveRefresh(for session: AuthSession) {
        let timeUntilRefresh = session.expiresAt.timeIntervalSinceNow - scheduledRefreshBuffer
        guard timeUntilRefresh > 0 else { return }
        scheduledRefreshTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(timeUntilRefresh))
            guard !Task.isCancelled, let self else { return }
            await self.attemptRefresh()
        }
    }
}
