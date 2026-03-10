import Foundation // Needed for UUID and Date used by the resend response contract.
import Vapor // Needed for Content conformance so Vapor can encode the DTO to JSON.

/// Response payload for signup draft resend-code requests.
///
/// This returns authoritative server timestamps so the frontend can render
/// resend cooldown and code-expiration timers without guessing.
struct SignupResendCodeResponseDTO: Content {

    let draftId: UUID // Echoes the active signup draft so the client can preserve flow continuity.
    let expiresAt: Date // Server-authoritative OTP expiration timestamp for countdown UI and submit gating.
    let resendAvailableAt: Date // Server-authoritative resend cooldown completion timestamp for button enablement.
}