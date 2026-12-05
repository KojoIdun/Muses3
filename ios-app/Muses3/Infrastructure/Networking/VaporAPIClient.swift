//
//  VaporAPIClient.swift
//  Muses3
//
//  Real networking implementation for the current authentication slice.
//
//  Architectural role:
//  - Implements the APIClient protocol.
//  - Owns shared HTTP client dependencies and JSON configuration.
//  - Delegates endpoint behavior to extension files grouped by endpoint family.
//
//  Important:
//  - This file should not contain feature presentation logic.
//  - This file should not decide app navigation.
//  - This file should stay small and act as the concrete transport root.
//

import Foundation // Needed for URL, URLSession, JSONEncoder, JSONDecoder, TimeInterval, and ISO8601 date formatting.

final class VaporAPIClient: APIClient { // Concrete implementation of the app's networking boundary for the current auth slice.
    actor AuthorizationRecoveryGate {
        // Stores the in-flight recovery Task so concurrent losers can await its
        // result rather than receiving false immediately. The previous implementation
        // returned false to every loser even when the winner refreshed successfully,
        // causing cascading .unauthorized errors across all concurrent requests.
        private var currentTask: Task<Bool, Never>?

        func run(_ operation: @escaping @Sendable () async -> Bool) async -> Bool {
            if let existing = currentTask {
                return await existing.value
            }
            let task = Task { await operation() }
            currentTask = task
            let result = await task.value
            currentTask = nil
            return result
        }
    }

    // MARK: - Dependencies

     let session: URLSession // Injected session keeps networking testable and prevents hidden global transport coupling.
     let baseURL: URL // Stored base URL ensures endpoints are built from one trusted root.
     let tokenStore: AuthTokenStore // Stored token persistence boundary allows authenticated endpoints to attach Authorization safely.
     let telemetry: InfrastructureTelemetry // Shared infrastructure telemetry lets every request emit normalized observability events.
     let onAuthorizationFailure: @Sendable (String) async -> Bool
     let authorizationRecoveryGate = AuthorizationRecoveryGate()
     var onSignupDraftUnavailable: (@MainActor (UUID, SignupDraftResumeResponse.Outcome) -> Void)?

    // MARK: - Constants

     let requestTimeout: TimeInterval = 30 // Central timeout keeps requests from hanging forever and gives the UI predictable failure behavior.

    // MARK: - JSON Coding

     let encoder: JSONEncoder // Shared encoder keeps all outbound JSON behavior consistent across every endpoint in this client.
     let decoder: JSONDecoder // Shared decoder keeps all inbound JSON behavior consistent across every endpoint in this client.

    // MARK: - Init

    init(
        session: URLSession = .shared, // Shared session is acceptable for runtime while still allowing tests to inject a mocked session.
        baseURL: URL = NetworkEnvironment.currentBaseURL, // Shared network environment keeps API and observability delivery pointed at the same backend root by default.
        tokenStore: AuthTokenStore, // Token store is injected so the client never reaches into global state.
        telemetry: InfrastructureTelemetry,
        onAuthorizationFailure: @escaping @Sendable (String) async -> Bool = { _ in false }
    ) {
        self.session = session // Persist transport dependency because every request execution depends on it.
        self.baseURL = baseURL // Persist base URL because all auth endpoints are derived from this root.
        self.tokenStore = tokenStore // Persist token store because authenticated requests will depend on it now or in upcoming slices.
        self.telemetry = telemetry // Persist infrastructure telemetry so shared networking can emit audits and analytics automatically.
        self.onAuthorizationFailure = onAuthorizationFailure

        let encoder = JSONEncoder() // Create one shared encoder so date formatting and JSON output stay identical across requests.
        encoder.dateEncodingStrategy = .iso8601 // Encode Date as ISO-8601 string because backend signup-start currently expects birthday in string form, not numeric timestamp.

        let decoder = JSONDecoder() // Create one shared decoder so response decoding stays identical across requests.
        decoder.dateDecodingStrategy = .iso8601 // Decode ISO-8601 strings consistently for any response DTOs that include dates now or later.

        self.encoder = encoder // Store configured encoder so request-body encoding always uses the same date strategy.
        self.decoder = decoder // Store configured decoder so response and error decoding always uses the same date strategy.
    }

    @discardableResult
    func handleAuthorizationFailure(reason: String) async -> Bool {
        await authorizationRecoveryGate.run {
            await self.onAuthorizationFailure(reason)
        }
    }
}
