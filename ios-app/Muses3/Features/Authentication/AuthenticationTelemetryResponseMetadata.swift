import Foundation

/// Backend-aligned telemetry metadata helpers for authentication response DTOs.
///
/// These helpers deliberately reuse already-decoded backend DTOs so telemetry stays
/// aligned with server contracts without inventing placeholder values like "none".
enum AuthenticationTelemetryResponseMetadata {

    static func login(from response: LoginResponseDTO) -> [String: String] {
        var metadata: [String: String] = [
            "session_issued": String(response.accessToken?.isEmpty == false),
            "verification_required": String(response.verificationRequired)
        ]

        if let expiresAt = response.accessTokenExpiresAt {
            metadata["session_expires_at"] = expiresAt.ISO8601Format()
        }

        if let verificationType = response.verificationType, verificationType.isEmpty == false {
            metadata["verification_type"] = verificationType
        }

        if let verificationExpiresAt = response.verificationExpiresAt {
            metadata["verification_expires_at"] = verificationExpiresAt.ISO8601Format()
        }

        if let verificationResendAvailableAt = response.verificationResendAvailableAt {
            metadata["verification_resend_available_at"] = verificationResendAvailableAt.ISO8601Format()
        }

        if let availableVerificationTypes = response.availableVerificationTypes,
           availableVerificationTypes.isEmpty == false {
            metadata["available_verification_types"] = availableVerificationTypes.joined(separator: ",")
        }

        return metadata
    }

    static func verificationResend(from response: VerificationResponseDTO) -> [String: String] {
        [
            "channel": response.channel,
            "expires_at": response.expiresAt.ISO8601Format(),
            "resend_available_at": response.resendAvailableAt.ISO8601Format()
        ]
    }

    static func signupCompleted(from response: SignupGuidelinesAcceptResponseDTO) -> [String: String] {
        [
            "draft_id": response.draftId.uuidString,
            "user_id": response.userId.uuidString,
            "has_accepted_tcpp": String(response.hasAcceptedTCPP),
            "guidelines_version_accepted": response.guidelinesVersionAccepted,
            "accepted_at": response.acceptedAt.ISO8601Format(),
            "next_step": response.nextStep
        ]
    }
}
