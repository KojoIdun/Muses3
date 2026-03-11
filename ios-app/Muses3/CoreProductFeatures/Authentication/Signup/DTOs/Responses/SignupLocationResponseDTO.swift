import Foundation // Needed for UUID echoed by backend for draft continuity.

/// Response payload returned after successful signup location-step submission.
struct SignupLocationResponseDTO: Codable, Sendable { // Codable enables JSON decoding and Sendable keeps concurrency usage explicit.

    /// Signup draft that was updated.
    let draftId: UUID // Echoes authoritative draft identity for client continuity.

    /// Server-accepted location permission choice.
    let locationPermissionGranted: Bool // Returned so client state mirrors persisted server truth.

    /// Server-accepted country code, if available.
    let countryCode: String? // Optional because location is skippable and reverse geocode may be partial.

    /// Server-accepted region code, if available.
    let regionCode: String? // Optional because location is skippable and reverse geocode may be partial.

    /// Server-accepted city, if available.
    let city: String? // Optional because location is skippable and reverse geocode may be partial.

    /// Backend-authoritative next step.
    let nextStep: String // Client routing should map this value rather than guessing.
}
