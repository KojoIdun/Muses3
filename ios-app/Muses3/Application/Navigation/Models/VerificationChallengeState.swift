import Foundation

/// Server-authored verification challenge timing carried across auth navigation.
///
/// This keeps verification screens aligned with backend-issued cooldown/expiry
/// state immediately after login or verification-method selection.
public struct VerificationChallengeState: Hashable, Sendable {
    public let channel: String
    public let expiresAt: Date?
    public let resendAvailableAt: Date?

    public init(channel: String, expiresAt: Date?, resendAvailableAt: Date?) {
        self.channel = channel
        self.expiresAt = expiresAt
        self.resendAvailableAt = resendAvailableAt
    }
}
