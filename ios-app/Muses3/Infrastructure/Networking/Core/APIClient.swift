//
//  APIClient.swift
//  Muses3
//
//  Defines the networking boundary for the application.
//  Interactors depend on this protocol rather than a concrete client.
//

import Foundation

// MARK: - APIClient Protocol

/// Defines the authentication networking contract used by the Auth feature slices.
///
/// This protocol must match the backend contract exactly so:
/// - request DTO encoding is correct,
/// - response DTO decoding is correct,
/// - feature interactors do not know transport details,
/// - tests can inject a mock client safely.
protocol APIClient { // Protocol boundary keeps features decoupled from concrete URLSession code.
    func resumeSignupDraft(_ draftId: UUID) async throws -> SignupDraftResumeResponse

    // MARK: - Login

    /// Performs authentication against the backend.
    ///
    /// Endpoint:
    /// POST /auth/login
    ///
    /// - Parameter request: Login credentials DTO.
    /// - Returns: LoginResponseDTO describing session or verification requirement.
    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO

    // MARK: - Existing User Verification

    /// Confirms an existing-user verification code.
    ///
    /// Endpoint:
    /// POST /auth/verify
    ///
    /// - Parameters:
    ///   - userID: User attempting verification.
    ///   - code: Verification code entered by the user.
    ///   - type: Verification channel ("email" or "phone").
    ///
    /// - Returns: LoginResponseDTO containing session token on success.
    func confirmVerification(
        userID: UUID,
        code: String,
        type: String
    ) async throws -> LoginResponseDTO

    /// Requests a resend of an existing-user verification code.
    ///
    /// Endpoint:
    /// POST /auth/resend
    ///
    /// - Parameters:
    ///   - userID: User requesting resend.
    ///   - type: Verification channel ("email" or "phone").
    func resendVerification(
        userID: UUID,
        type: String
    ) async throws -> VerificationResponseDTO

    // MARK: - Signup

    /// Starts a new signup draft.
    ///
    /// Endpoint:
    /// POST /auth/signup/start
    ///
    /// - Parameter request: Draft-start request containing birthday, method, and identifier.
    /// - Returns: SignupStartResponseDTO containing draft identity and next-step metadata.
    func startSignup(
        _ request: SignupStartRequestDTO
    ) async throws -> SignupStartResponseDTO

    /// Checks and reserves a username for the active signup draft.
    ///
    /// Endpoint:
    /// POST /auth/signup/username/check
    ///
    /// - Parameter request: Draft id plus raw username.
    /// - Returns: SignupUsernameCheckResponseDTO describing reservation result and next step.
    func checkSignupUsername(
        _ request: SignupUsernameCheckRequestDTO
    ) async throws -> SignupUsernameCheckResponseDTO

    /// Attaches a password to the active signup draft.
    ///
    /// Endpoint:
    /// POST /auth/signup/password
    ///
    /// - Parameter request: Draft id plus raw password.
    /// - Returns: SignupPasswordResponseDTO describing the next step.
    func submitSignupPassword(
        _ request: SignupPasswordRequestDTO
    ) async throws -> SignupPasswordResponseDTO

    /// Confirms a signup draft identifier verification code.
    ///
    /// Endpoint:
    /// POST /auth/signup/verify
    ///
    /// - Parameter request: Draft id, code, and channel type.
    /// - Returns: SignupVerifyCodeResponseDTO describing verification success and continuation.
    func confirmSignupVerification(
        _ request: SignupVerifyCodeDTO
    ) async throws -> SignupVerifyCodeResponseDTO
    
    func resendSignupVerificationCode(
        _ request: SignupResendCodeRequestDTO
    ) async throws -> SignupResendCodeResponseDTO
    
    /// Attaches a display name to the active signup draft.
    ///
    /// Endpoint:
    /// POST /auth/signup/display-name
    ///
    /// - Parameter request: Draft id plus raw display name.
    /// - Returns: SignupDisplayNameResponseDTO describing the next step.
    func submitSignupDisplayName(
        _ request: SignupDisplayNameRequestDTO
    ) async throws -> SignupDisplayNameResponseDTO

    /// Attaches location permission choice and optional coarse location to the active signup draft.
    ///
    /// Endpoint:
    /// POST /auth/signup/location
    ///
    /// - Parameter request: Draft id, permission choice, and optional location fields.
    /// - Returns: SignupLocationResponseDTO describing accepted values and the next step.
    func submitSignupLocation(
        _ request: SignupLocationRequestDTO
    ) async throws -> SignupLocationResponseDTO

    /// Attaches a role to the active signup draft.
    ///
    /// Endpoint:
    /// POST /auth/signup/role
    ///
    /// - Parameter request: Draft id plus selected role value.
    /// - Returns: SignupRoleResponseDTO describing the accepted role and next step.
    func submitSignupRole(
        _ request: SignupRoleRequestDTO
    ) async throws -> SignupRoleResponseDTO

    func submitSignupInterests(
        _ request: SignupInterestsRequestDTO
    ) async throws -> SignupInterestsResponseDTO

    /// Submits signup profile-photo step data.
    ///
    /// Endpoint:
    /// POST /auth/signup/profile-photo
    func submitSignupProfilePhoto(
        _ request: SignupProfilePhotoRequestDTO
    ) async throws -> SignupProfilePhotoResponseDTO

    /// Accepts signup guidelines/legal gate and finalizes draft.
    ///
    /// Endpoint:
    /// POST /auth/signup/guidelines/accept
    func acceptSignupGuidelines(
        _ request: SignupGuidelinesAcceptRequestDTO
    ) async throws -> SignupGuidelinesAcceptResponseDTO

    /// Rolls the active signup draft back by one server-authoritative step.
    func moveSignupDraftBack(
        _ request: SignupBackRequestDTO
    ) async throws -> SignupBackResponseDTO

    // MARK: - Media

    /// Requests a presigned S3 PUT URL for direct-to-S3 media upload.
    ///
    /// Endpoint:
    /// POST /media/presigned-upload
    ///
    /// The caller should:
    ///   1. PUT the file to the returned `uploadURL` using MediaUploadService.
    ///   2. Submit the returned `storageKey` to the relevant backend endpoint.
    ///
    /// - Parameters:
    ///   - purpose:     Semantic intent of the upload (see MediaPurpose constants).
    ///   - contentType: MIME type of the file being uploaded (e.g. "image/jpeg").
    ///   - draftId:     Required for signup-scope uploads; nil for authenticated uploads (future).
    /// - Returns: PresignedUploadResponseDTO containing the S3 PUT URL and storage key.
    func requestPresignedUpload(
        purpose: String,
        contentType: String,
        draftId: UUID?
    ) async throws -> PresignedUploadResponseDTO

    // MARK: - Device Push Token

    /// Registers a device push token for push notification delivery.
    ///
    /// Endpoint:
    /// POST /auth/device-token
    func registerDevicePushToken(token: String, platform: String) async throws

    // MARK: - Logout

    /// Revokes the server-side session identified by the given bearer token.
    ///
    /// Endpoint:
    /// POST /auth/logout
    ///
    /// This method accepts an explicit bearer token rather than reading from the
    /// Keychain, so it can be called after the local session has already been
    /// cleared — for example when replaying a pending offline revocation on
    /// the next app launch.
    ///
    /// - Parameter bearerToken: The raw access token to revoke.
    func logout(bearerToken: String) async throws
}







