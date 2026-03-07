import Foundation // Needed for UUID and basic value types used by the DTO.
import Vapor // Needed for Content conformance so Vapor can decode JSON into this type.

/// Request payload for submitting a verification code.
///
/// This DTO is used at the HTTP boundary only.
/// It should not be used as an internal domain model.
struct VerifyCodeDTO: Content {

    let userId: UUID // Identifies which user is attempting verification so server can lookup the correct VerificationCode record.
    let code: String // User-entered code that must be validated and verified against the stored bcrypt hash.
    let type: String // Channel type (e.g. "email") so server knows which verification flag to update and which code bucket to check.
    
}
