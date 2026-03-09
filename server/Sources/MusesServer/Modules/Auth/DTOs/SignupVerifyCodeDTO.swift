import Foundation // Needed for UUID used to identify the signup draft being verified.
import Vapor // Needed for Content so Vapor can decode JSON request bodies into this DTO.

/// Request payload for verifying a signup draft's identifier code.
///
/// This DTO is intentionally separate from `VerifyCodeDTO` because:
/// - `VerifyCodeDTO` targets a real persisted user verification flow
/// - this DTO targets a signup draft verification flow
/// - using `draftId` instead of `userId` keeps the boundary explicit
struct SignupVerifyCodeDTO: Content, Sendable {

    /// Identifies which signup draft is attempting identifier verification.
    ///
    /// This is the authoritative draft identity created during `/auth/signup/start`.
    let draftId: UUID

    /// User-entered verification code for the signup draft challenge.
    ///
    /// This value is still untrusted boundary input and must be sanitized and verified
    /// against the stored hashed challenge code server-side.
    let code: String

    /// Verification channel for this draft challenge.
    ///
    /// Expected values for now:
    /// - "email"
    /// - "phone"
    let type: String
}