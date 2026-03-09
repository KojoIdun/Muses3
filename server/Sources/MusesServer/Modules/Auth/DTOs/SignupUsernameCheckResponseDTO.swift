import Foundation // Needed for UUID and Date used in the response payload.
import Vapor // Needed for Content so Vapor can encode this DTO as JSON.

/// Response payload for username availability and reservation during signup.
struct SignupUsernameCheckResponseDTO: Content, Sendable {

    /// The signup draft that owns the successful reservation attempt.
    let draftId: UUID

    /// The original username the server accepted after validation.
    let username: String

    /// Stable normalized representation used for uniqueness and reservation checks.
    let normalizedUsername: String

    /// Whether the username is currently available and now reserved for this draft.
    let isAvailable: Bool

    /// The next step the client should show if this succeeded.
    let nextStep: String

    /// Expiration time of the reservation so the client can recover cleanly if it lapses.
    let reservationExpiresAt: Date
}