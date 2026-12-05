//
//  SignupInteractor.swift
//  Muses
//  Created by Kojo  on 3/8/26.
//
//  Shared signup business-logic boundary.
//
//  This interactor:
//  - sanitizes and validates flow inputs before networking
//  - calls the API client for draft creation
//  - calls the API client for draft verification
//  - calls the API client for username availability
//  - calls the API client for signup verification-code resend
//  - returns typed DTO responses back to the presenter
//
//  It intentionally does not own SwiftUI state or navigation.
//

import Foundation // Needed for Date and UUID types referenced by the protocol surface.
import UIKit // Needed for UIImage used in the profile photo upload method.

/// Business-logic boundary for the signup flow.
///
/// This protocol keeps the presenter decoupled from the concrete interactor implementation.
protocol SignupInteracting { // Protocol boundary allows tests to inject a fake interactor and keeps presenter logic isolated.
    func resumeSignupDraft(_ draftId: UUID) async throws -> SignupDraftResumeResponse

    /// Starts the signup draft on the backend.
    func startSignup(
        birthday: Date, // Birthday collected earlier in the signup flow.
        method: String, // Selected identifier method, currently email or phone.
        email: String?, // Optional email when email signup was selected.
        phone: String? // Optional phone when phone signup was selected.
    ) async throws -> SignupStartResponseDTO // Returns typed draft-start response from backend.

    /// Verifies the signup draft's identifier code on the backend.
    func verifySignupCode(
        draftId: UUID, // Draft identity used by backend to resolve the active signup attempt.
        code: String, // Raw verification code candidate typed by the user.
        type: String // Channel type, currently expected to be email or phone.
    ) async throws -> SignupVerifyCodeResponseDTO // Returns typed verification response from backend.

    /// Checks and reserves a username for the signup draft on the backend.
    func checkSignupUsername(
        draftId: UUID, // Draft identity used by backend to resolve username reservation ownership.
        username: String // Raw username candidate typed by the user.
    ) async throws -> SignupUsernameCheckResponseDTO // Returns typed username availability/reservation response.

    /// Requests a fresh signup draft verification code from the backend.
    func resendSignupVerificationCode(
        draftId: UUID, // Draft identity used by backend to resolve which verification challenge bucket to refresh.
        type: String // Channel type, currently expected to be email or phone.
    ) async throws -> SignupResendCodeResponseDTO // Returns typed resend response containing authoritative resend timing data.

    /// Attaches a password to the active signup draft on the backend.
    func submitSignupPassword(
        draftId: UUID, // Draft identity used by backend to resolve which signup draft should receive the password hash.
        password: String // Raw password typed by the user that must be sanitized and validated before transport.
    ) async throws -> SignupPasswordResponseDTO // Returns typed next-step metadata from the backend.
    
    /// Attaches a display name to the active signup draft on the backend.
    func submitSignupDisplayName(
        draftId: UUID, // Draft identity used by backend to resolve which signup draft should receive the display name.
        displayName: String // Raw display name typed by the user that must be sanitized and validated before transport.
    ) async throws -> SignupDisplayNameResponseDTO // Returns typed next-step metadata from the backend.

    /// Attaches location permission choice and optional coarse location to the active signup draft on the backend.
    func submitSignupLocation(
        draftId: UUID, // Draft identity used by backend to resolve which signup draft should receive location-step data.
        locationPermissionGranted: Bool, // Explicit user choice from the location prompt step.
        countryCode: String?, // Optional coarse country code from reverse geocoding.
        regionCode: String?, // Optional coarse region/state code from reverse geocoding.
        city: String? // Optional coarse city/locality from reverse geocoding.
    ) async throws -> SignupLocationResponseDTO // Returns typed accepted values and next-step metadata from the backend.

    /// Attaches a selected role to the active signup draft on the backend.
    func submitSignupRole(
        draftId: UUID, // Draft identity used by backend to resolve which signup draft should receive the selected role.
        role: String // Raw role value selected by the user that must be sanitized and validated before transport.
    ) async throws -> SignupRoleResponseDTO // Returns typed accepted role and next-step metadata from the backend.

    func submitSignupInterests(
        draftId: UUID,
        interests: [String]
    ) async throws -> SignupInterestsResponseDTO

    /// Submits profile-photo step state to the active signup draft.
    func submitSignupProfilePhoto(
        draftId: UUID,
        hasProfilePhoto: Bool,
        profilePhotoUploadKey: String?
    ) async throws -> SignupProfilePhotoResponseDTO

    /// Full profile-photo upload pipeline in one call:
    ///   1. Requests a presigned S3 upload URL from POST /media/presigned-upload.
    ///   2. Uploads the image bytes directly to S3 using MediaUploadService.
    ///   3. Submits the resulting S3 key via POST /auth/signup/profile-photo.
    ///
    /// Called by the presenter when the user taps Continue with a photo selected.
    func uploadAndRegisterProfilePhoto(
        draftId: UUID,
        image: UIImage
    ) async throws -> SignupProfilePhotoResponseDTO

    /// Accepts guidelines/legal gate and finalizes signup draft.
    func acceptSignupGuidelines(
        draftId: UUID,
        hasAcceptedTCPP: Bool,
        guidelinesVersion: String
    ) async throws -> SignupGuidelinesAcceptResponseDTO

    /// Rolls the active signup draft backward by one server-authoritative step.
    func moveSignupDraftBack(
        draftId: UUID
    ) async throws -> SignupBackResponseDTO

}

final class SignupInteractor: SignupInteracting { // Concrete interactor for shared signup business logic across all current signup steps.

    // MARK: - Dependencies

    let apiClient: any APIClient // Networking boundary dependency used to talk to the backend from step-specific extension files.
    let telemetry: AuthenticationFeatureTelemetry

    // MARK: - Init

    init(apiClient: any APIClient, telemetry: AuthenticationFeatureTelemetry) { // Injecting the protocol keeps the interactor testable and decoupled from concrete transport.
        self.apiClient = apiClient // Store client dependency because all backend signup calls depend on it.
        self.telemetry = telemetry
    }
}


extension SignupInteractor {
    func resumeSignupDraft(_ draftId: UUID) async throws -> SignupDraftResumeResponse {
        try await apiClient.resumeSignupDraft(draftId)
    }
}
