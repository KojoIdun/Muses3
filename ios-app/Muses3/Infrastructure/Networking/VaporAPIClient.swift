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

    private static let defaultBaseURL = TransportSecurityPolicy.validatedBaseURL(
        NetworkEnvironment.resolveBaseURL()
    )

    // MARK: - Dependencies

     let session: URLSession // Injected session keeps networking testable and prevents hidden global transport coupling.
     let baseURL: URL // Stored base URL ensures endpoints are built from one trusted root.
     let tokenStore: AuthTokenStore // Stored token persistence boundary allows authenticated endpoints to attach Authorization safely.

    // MARK: - Constants

     let requestTimeout: TimeInterval = 30 // Central timeout keeps requests from hanging forever and gives the UI predictable failure behavior.

    // MARK: - JSON Coding

     let encoder: JSONEncoder // Shared encoder keeps all outbound JSON behavior consistent across every endpoint in this client.
     let decoder: JSONDecoder // Shared decoder keeps all inbound JSON behavior consistent across every endpoint in this client.

    // MARK: - Init

    init(
        session: URLSession = .shared, // Shared session is acceptable for runtime while still allowing tests to inject a mocked session.
        baseURL: URL = VaporAPIClient.defaultBaseURL, // Read the API root from environment first so non-local builds do not depend on a developer workstation IP.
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
        self.decoder = decoder // Store configured decoder so response and error decoding always uses the same date strategy.
    }
}
