import Foundation

/// Backend-aligned telemetry metadata helpers for signup interactor success events.
///
/// Why these helpers exist:
/// - keep interactor telemetry field choices consistent across every signup step,
/// - map from the exact decoded backend response DTOs the client already depends on,
/// - avoid logging raw user content or secret material such as draft tokens, usernames,
///   display names, city names, or upload keys while still preserving useful shape info.
enum SignupTelemetryMetadata {

    static func start(from response: SignupStartResponseDTO, method: String) -> [String: String] {
        [
            "method": method,
            "verification_method": response.verificationMethod,
            "next_step": response.nextStep,
            "expires_at": response.expiresAt.ISO8601Format()
        ]
    }

    static func verifyCode(from response: SignupVerifyCodeResponseDTO) -> [String: String] {
        [
            "identifier_verified": String(response.identifierVerified),
            "next_step": response.nextStep
        ]
    }

    static func resendCode(from response: SignupResendCodeResponseDTO) -> [String: String] {
        [
            "expires_at": response.expiresAt.ISO8601Format(),
            "resend_available_at": response.resendAvailableAt.ISO8601Format()
        ]
    }

    static func usernameCheck(from response: SignupUsernameCheckResponseDTO) -> [String: String] {
        [
            "is_available": String(response.isAvailable),
            "next_step": response.nextStep,
            "reservation_expires_at": response.reservationExpiresAt.ISO8601Format()
        ]
    }

    static func password(from response: SignupPasswordResponseDTO) -> [String: String] {
        [
            "next_step": response.nextStep
        ]
    }

    static func displayName(from response: SignupDisplayNameResponseDTO) -> [String: String] {
        [
            "next_step": response.nextStep
        ]
    }

    static func location(from response: SignupLocationResponseDTO) -> [String: String] {
        [
            "location_permission_granted": String(response.locationPermissionGranted),
            "has_country_code": String(response.countryCode != nil),
            "has_region_code": String(response.regionCode != nil),
            "has_city": String(response.city != nil),
            "next_step": response.nextStep
        ]
    }

    static func role(from response: SignupRoleResponseDTO) -> [String: String] {
        [
            "role": response.role,
            "next_step": response.nextStep
        ]
    }

    static func interests(from response: SignupInterestsResponseDTO) -> [String: String] {
        [
            "interest_count": String(response.interests.count),
            "next_step": response.nextStep
        ]
    }

    static func profilePhoto(from response: SignupProfilePhotoResponseDTO) -> [String: String] {
        [
            "has_profile_photo": String(response.hasProfilePhoto),
            "has_profile_photo_upload_key": String(response.profilePhotoUploadKey != nil),
            "next_step": response.nextStep
        ]
    }

    static func guidelines(from response: SignupGuidelinesAcceptResponseDTO) -> [String: String] {
        [
            "has_accepted_tcpp": String(response.hasAcceptedTCPP),
            "guidelines_version_accepted": response.guidelinesVersionAccepted,
            "accepted_at": response.acceptedAt.ISO8601Format(),
            "user_id": response.userId.uuidString,
            "next_step": response.nextStep
        ]
    }

    static func back(from response: SignupBackResponseDTO) -> [String: String] {
        [
            "current_step": response.currentStep,
            "expires_at": response.expiresAt.ISO8601Format()
        ]
    }
}
