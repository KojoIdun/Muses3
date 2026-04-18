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

    // Single-flight gate: concurrent callers while a refresh is in-flight await this
    // task's result instead of issuing duplicate POSTs to /auth/refresh. Sending the
    // same refresh token twice triggers server-side reuse detection and forces sign-out.
    private var refreshTask: Task<Bool, Never>?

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

    // Coalesces concurrent callers — if a refresh is already in-flight every
    // concurrent caller awaits the same Task and receives its result.
    // Retries up to 3 times with exponential backoff, but ONLY for transient
    // failures (network errors, 5xx). Permanent failures (4xx: revoked token,
    // malformed request) do not retry — retrying a revoked token would escalate
    // reuse-detection and trigger a full family revocation on the server.
    @discardableResult
    func attemptRefresh(fallbackUserID: UserID? = nil) async -> Bool {
        if let existing = refreshTask {
            return await existing.value
        }
        let task = Task {
            await self.executeRefresh(fallbackUserID: fallbackUserID)
        }
        refreshTask = task
        let result = await task.value
        refreshTask = nil
        return result
    }

    private func executeRefresh(fallbackUserID: UserID?) async -> Bool {
        for attempt in 1...3 {
            switch await performRefreshAttempt(fallbackUserID: fallbackUserID) {
            case .success:
                return true
            case .permanent:
                return false
            case .transient:
                guard attempt < 3 else { return false }
                try? await Task.sleep(for: .seconds(Double(attempt) * 2))
            }
        }
        return false
    }

    private enum RefreshAttemptResult {
        case success
        case transient  // network error or 5xx — worth retrying
        case permanent  // 4xx (revoked, malformed) — retrying will not help
    }

    private func performRefreshAttempt(fallbackUserID: UserID? = nil) async -> RefreshAttemptResult {
        guard let refreshToken = tokenStore.readRefreshToken(),
              refreshToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        else { return .permanent }

        let url = baseURL.appendingPathComponent("auth").appendingPathComponent("refresh")
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let body = try? encoder.encode(RefreshSessionRequestDTO(refreshToken: refreshToken)) else {
            return .permanent
        }
        request.httpBody = body

        guard let (data, response) = try? await session.data(for: request) else {
            return .transient  // network-level failure (timeout, no connectivity)
        }
        guard let http = response as? HTTPURLResponse else {
            return .transient
        }

        switch http.statusCode {
        case 200:
            guard let dto = try? decoder.decode(RefreshSessionResponseDTO.self, from: data) else {
                return .permanent  // 200 with undecipherable body — not a transient issue
            }
            let targetUserID = sessionManager.currentSession?.userID ?? fallbackUserID
            guard let targetUserID else { return .permanent }
            tokenStore.save(dto.accessToken)
            tokenStore.saveRefreshToken(dto.refreshToken)
            sessionManager.startSession(for: targetUserID, token: dto.accessToken, issuedAt: Date(), expiresAt: dto.accessTokenExpiresAt)
            return .success
        case 400...499:
            return .permanent  // client error — revoked token, bad format, etc.
        default:
            return .transient  // 5xx or unexpected — retry is reasonable
        }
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
        // Random jitter (0–60 s) spreads refresh storms when many devices share
        // the same session-issuance window (e.g. after a push-notification campaign).
        let jitter = Double.random(in: 0...60)
        scheduledRefreshTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(timeUntilRefresh + jitter))
            guard !Task.isCancelled, let self else { return }
            await self.attemptRefresh()
        }
    }
}
