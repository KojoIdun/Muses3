import Foundation // Needed for UUID because location submission is draft-bound.
import Vapor // Needed for Content so Vapor can decode request JSON into this DTO.

/// Request payload for attaching location-permission result and optional coarse location to an existing signup draft.
struct SignupLocationRequestDTO: Content, Sendable { // Content enables request decoding and Sendable keeps concurrency usage explicit.

    /// Signup draft being updated.
    let draftId: UUID // Required because mid-signup writes are draft-scoped.

    /// Whether the user explicitly granted location permission.
    let locationPermissionGranted: Bool // True only when the user accepted iOS location permission for this step.

    /// Optional coarse country code (for example: US).
    let countryCode: String? // Optional because permission can be denied or coarse lookup can fail.

    /// Optional coarse region/state code.
    let regionCode: String? // Optional because permission can be denied or coarse lookup can fail.

    /// Optional coarse city/locality.
    let city: String? // Optional because permission can be denied or coarse lookup can fail.
}
