//
//  SignupFlowState.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import Foundation
import Combine
import UIKit

/// Central source of truth for the entire signup flow.
///
/// This object:
/// - tracks birthday
/// - tracks chosen signup method
/// - tracks entered identifier values
/// - stores draft identity returned by the backend
/// - tracks which step is currently visible
/// - controls forward/back navigation
/// - allows cancellation/reset
///
/// Every signup screen reads and mutates this state.
@MainActor
final class SignupFlowState: ObservableObject { // ObservableObject is required so SwiftUI updates when signup flow state changes.

    /// Birthday collected during the first signup step.
    ///
    /// This value is sent to `/auth/signup/start`.
    @Published var birthday: Date? // Stored centrally so later steps do not need to re-ask for birthday.

    /// Signup method selected by the user.
    ///
    /// Expected values:
    /// - "email"
    /// - "phone"
    @Published var method: String? // Stored centrally because the identifier entry screen depends on which method was chosen.

    /// Draft email value when the user chose the email path.
    @Published var email: String? // Stored centrally so the identifier step and verification step can both reference the same value.

    /// Draft phone value when the user chose the phone path.
    @Published var phone: String? // Stored centrally so the identifier step and verification step can both reference the same value.

    /// Draft id created by `/auth/signup/start`.
    @Published var draftId: UUID? // Stored centrally because all later draft-bound requests depend on it.

    /// Draft token returned by `/auth/signup/start`.
    @Published var draftToken: String? // Stored centrally for resumable draft continuity as the flow expands.

    /// Draft expiration timestamp returned by the backend.
    @Published var draftExpiresAt: Date? // Stored centrally so foreground resume guards can restart expired signup flows deterministically.

    /// Verification method returned by the backend for the active draft.
    @Published var verificationMethod: String? // Stored centrally so the verification screen knows which channel is active.

    /// Verification challenge expiration returned by the backend for the active draft.
    @Published var verificationChallengeExpiresAt: Date? // Stored centrally so the verification screen can reflect server-authoritative OTP lifetime.

    /// Verification resend availability returned by the backend for the active draft.
    @Published var verificationResendAvailableAt: Date? // Stored centrally so resend UX can stay aligned with server cooldown policy.

    /// Current step of the signup UI.
    @Published var step: SignupStep = .birthday // The flow container switches visible screens from this single source of truth.
    
    /// Draft display name collected during the signup profile-completion phase.
    @Published var displayName: String? // Stored centrally so the display-name step and later completion steps share one source of truth.

    /// Draft location permission choice collected during the location step.
    @Published var locationPermissionGranted: Bool? // Stored centrally so later steps can branch on whether location was explicitly allowed.

    /// Draft coarse country code collected during location step when available.
    @Published var locationCountryCode: String? // Stored centrally so role/guidelines completion can reference location context if needed.

    /// Draft coarse region/state code collected during location step when available.
    @Published var locationRegionCode: String? // Stored centrally so later steps can reuse the accepted value without duplicate lookup.

    /// Draft coarse city/locality collected during location step when available.
    @Published var locationCity: String? // Stored centrally so later steps can reuse the accepted value without duplicate lookup.

    /// Draft role selected during role step.
    @Published var role: String? // Stored centrally so later profile-completion steps can reference the selected role.
    @Published var fashionInterests: [String] = [] // Stored centrally so interests step and downstream signup completion can share one source of truth.
    /// Rendered profile photo image selected and cropped by the user during the profile-photo step.
    ///
    /// This holds the actual UIImage that still needs to be uploaded to S3. It is set by
    /// SignupProfilePhotoView when the user saves their crop, and cleared by the presenter
    /// after a successful upload (or on cancel/reset).
    ///
    /// Lifecycle:
    ///   Set    → SignupProfilePhotoView.saveEditedPhoto() stores the rendered UIImage here.
    ///   Read   → SignupPresenter reads it when the user taps Continue.
    ///   Upload → SignupInteractor uploads it to S3 and then sets profilePhotoUploadKey.
    ///   Clear  → cancel() clears it along with all other signup state.
    @Published var selectedProfilePhoto: UIImage? // Holds the pre-upload image; nil after successful upload or cancellation.

    @Published var profilePhotoUploadKey: String? // S3 object key assigned after successful upload; nil until upload succeeds.
    @Published var hasAcceptedTCPP: Bool = false // Stored centrally so guidelines accept button state and draft finalization state stay synchronized.

    // MARK: - Step Counter

    var stepIndex: Int { // Derived counter value used by the signup header.
        step.index // Delegates numeric position to SignupStep so step math stays centralized.
    }

    var totalSteps: Int { // Derived total count value used by the signup header.
        SignupStep.total // Delegates total-count math to SignupStep so the UI stays consistent.
    }

    // MARK: - Navigation

    func next() { // Advances to the next signup step when the current step succeeds.

        guard let index = SignupStep.allCases.firstIndex(of: step) else { return } // Defensive guard prevents invalid enum lookup from crashing the flow.
        let nextIndex = index + 1 // Compute the next array index from the current step position.
        guard nextIndex < SignupStep.allCases.count else { return } // Prevent walking past the final step.
        step = SignupStep.allCases[nextIndex] // Move the flow to the next declared step.
    }

    func back() { // Moves backward one signup step when the user taps the back control.

        guard let index = SignupStep.allCases.firstIndex(of: step) else { return } // Defensive guard prevents invalid enum lookup from crashing the flow.
        let previousIndex = index - 1 // Compute the previous array index from the current step position.
        guard previousIndex >= 0 else { return } // Prevent walking before the first step.
        step = SignupStep.allCases[previousIndex] // Move the flow to the previous declared step.
    }

    func cancel() { // Resets all signup state when the user abandons the flow.

        birthday = nil // Clear birthday because abandoned signup should not keep stale personal data in memory.
        method = nil // Clear selected method so a future signup starts cleanly.
        email = nil // Clear email because it is sensitive user input.
        phone = nil // Clear phone because it is sensitive user input.
        draftId = nil // Clear draft identity because the flow is no longer continuing that draft.
        draftToken = nil // Clear resumable token because the flow is abandoning the draft.
        draftExpiresAt = nil // Clear expiration metadata because abandoned signup should not keep stale timeout state.
        verificationMethod = nil // Clear verification metadata because the flow is resetting.
        verificationChallengeExpiresAt = nil // Clear verification challenge expiry because the flow is resetting.
        verificationResendAvailableAt = nil // Clear verification resend timing because the flow is resetting.
        displayName = nil // Clear display name because abandoned signup should not keep stale profile data in memory.
        locationPermissionGranted = nil // Clear location permission choice because abandoned signup should not keep stale consent state in memory.
        locationCountryCode = nil // Clear coarse location country because abandoned signup should not keep stale location data in memory.
        locationRegionCode = nil // Clear coarse location region because abandoned signup should not keep stale location data in memory.
        locationCity = nil // Clear coarse location city because abandoned signup should not keep stale location data in memory.
        role = nil // Clear role because abandoned signup should not keep stale role-selection data in memory.
        fashionInterests = [] // Clear selected interests because abandoned signup should not keep stale preference data in memory.
        selectedProfilePhoto = nil // Clear the pre-upload image because abandoned signup should not retain image data in memory.
        profilePhotoUploadKey = nil // Clear the S3 key because abandoned signup should not keep stale media linkage in memory.
        hasAcceptedTCPP = false // Reset legal acceptance state because a fresh signup must require explicit acceptance again.
        step = .birthday // Reset to the first visible step so a future signup starts deterministically.
    }
}
