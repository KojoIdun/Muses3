import Foundation // Needed for UUID used in location step response payload.
import Vapor // Needed for Content so Vapor can encode this DTO as JSON.

/// Response payload for successful signup location-step submission.
struct SignupLocationResponseDTO: Content, Sendable { // Content enables response encoding and Sendable keeps concurrency usage explicit.

    /// Signup draft that was updated.
    let draftId: UUID // Echoes authoritative draft identity for client continuity.

    /// Server-accepted location permission choice.
    let locationPermissionGranted: Bool // Returned so client flow state matches persisted server truth.

    /// Server-accepted country code, if available.
    let countryCode: String? // Optional because location is skippable and reverse geocode may be partial.

    /// Server-accepted region code, if available.
    let regionCode: String? // Optional because location is skippable and reverse geocode may be partial.

    /// Server-accepted city, if available.
    let city: String? // Optional because location is skippable and reverse geocode may be partial.

    /// Next signup step from server-authoritative progression.
    let nextStep: String // Client should route from this value instead of guessing.
}
