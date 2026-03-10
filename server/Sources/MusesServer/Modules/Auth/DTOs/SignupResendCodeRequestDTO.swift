import Foundation // Needed for UUID used by the resend request payload.
import Vapor // Needed for Content conformance so Vapor can decode JSON into this DTO.

/// Request payload for resending a signup draft verification code.
struct SignupResendCodeRequestDTO: Content {

    let draftId: UUID // Identifies which signup draft needs a fresh verification code.
    let type: String // Channel type, currently expected to be "email" or "phone".
}