//
//  VaporAPIClient.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  Concrete implementation of APIClient.
//  This is currently a stub for vertical completion.
//  Replace with real networking once spine is verified.
//

import Foundation

final class VaporAPIClient: APIClient { // Conforms to the APIClient protocol.

    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO {
        // TEMP STUB IMPLEMENTATION
        // This simulates a successful login so we can verify session + routing.
        // Replace with real URLSession networking later.

        try await Task.sleep(nanoseconds: 500_000_000) // Simulate network delay (0.5 seconds).

        return LoginResponseDTO(userId: UUID().uuidString) // Return fake user ID for vertical slice test.
    }
}
