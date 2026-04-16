//
//  ProfileAPIClient.swift
//  Muses3
//
//  Networking boundary for the Profile feature slice.
//  Deliberately separate from APIClient (auth) so each protocol surface
//  stays minimal and features depend only on what they actually use.
//

import Foundation

/// Defines the networking contract for profile read operations.
///
/// Kept separate from `APIClient` so:
/// - Profile interactors do not depend on auth-only methods.
/// - Auth interactors are not polluted with profile methods.
/// - Each slice is independently mockable and testable.
protocol ProfileAPIClient {

    /// Fetches the owner-mode profile projection for the authenticated user.
    ///
    /// Endpoint: GET /profiles/{userID}/owner
    ///
    /// Requires a valid bearer token. The server verifies that the
    /// authenticated user's JWT `sub` claim matches the requested `userID`
    /// before returning the owner-mode projection. Any mismatch yields 403.
    ///
    /// - Parameter userID: The authenticated user's strongly-typed ID.
    /// - Returns: Full owner-mode profile data including private metrics.
    func fetchOwnerProfile(userID: UserID) async throws -> ProfileOwnerResponseDTO
}
