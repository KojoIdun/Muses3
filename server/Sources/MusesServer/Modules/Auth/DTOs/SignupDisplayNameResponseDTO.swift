import Foundation // Needed for UUID used in the response payload.
import Vapor // Needed for Content so Vapor can encode this DTO as JSON.

/// Response payload for successful signup display-name submission.
struct SignupDisplayNameResponseDTO: Content, Sendable { // Content is required for Vapor response encoding and Sendable keeps concurrency usage explicit.

    /// The signup draft that was successfully updated.
    let draftId: UUID // Echoes the authoritative draft id so the client can keep continuity stable.

    /// The exact display name value the server accepted after sanitization.
    let displayName: String // Returning server-accepted text keeps client state aligned with persisted server truth.

    /// The next step the client should show after display name succeeds.
    let nextStep: String // Client routing stays server-authoritative by advancing from this explicit next-step value.
}