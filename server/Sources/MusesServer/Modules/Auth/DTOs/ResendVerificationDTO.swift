import Foundation // Needed for UUID used by the DTO.
import Vapor // Needed for Content conformance so Vapor can decode JSON into this type.

/// Request payload for resending a verification code.
///
/// This keeps resend separated from login so the client can implement "Resend code" UX safely.
struct ResendVerificationDTO: Content {

    let userId: UUID // Identifies the user requesting a resend so server can load destination from the user record.
    let type: String // Channel type (e.g. "email") to select the correct resend behavior and destination.
}