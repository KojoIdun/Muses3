//
//  SignupStep.swift
//  MusesServer
//
//  Represents the canonical signup step ordering for the backend.
//
//  IMPORTANT:
//  This enum must stay aligned with the frontend SignupStep enum so
//  client navigation and backend enforcement remain consistent.
//

import Foundation // Needed for raw value enum behavior and standard Swift utilities.

/// Canonical backend representation of signup pipeline steps.
///
/// This enum is used for:
/// - validating signup progression
/// - preventing step skipping
/// - allowing safe backward editing
/// - keeping client and server flows synchronized
enum SignupStep: String, CaseIterable, Codable, Sendable { // Codable allows DTO transport; Sendable keeps concurrency safe.

    case birthday
    case method
    case identifier
    case verify_identifier
    case username
    case password
    case display_name
    case location
    case role
    case signup_interests
    case profile_photo
    case guidelines

}

// MARK: - Step Ordering

extension SignupStep {

    /// Numeric ordering used for server-side progression validation.
    ///
    /// Lower values occur earlier in the signup flow.
    var order: Int { // Order is derived from enum declaration position to avoid manual numbering bugs.
        SignupStep.allCases.firstIndex(of: self)! // Safe because the enum case must exist in allCases.
    }

}

// MARK: - Step Progression Helpers

extension SignupStep {

    /// Returns true if the current step has reached or passed the required step.
    ///
    /// Example:
    /// current = location
    /// required = displayName
    ///
    /// location >= displayName → true
    func hasReached(_ required: SignupStep) -> Bool { // Used by services to allow editing of earlier steps.
        return self.order >= required.order // Later steps are considered valid for earlier step access.
    }

    /// Returns true if the current step is allowed to advance to the next step.
    ///
    /// Example:
    /// current = displayName
    /// next = location → allowed
    func canAdvance(to next: SignupStep) -> Bool { // Used to prevent skipping steps.
        return next.order == self.order + 1 // Only the immediate next step is allowed.
    }

}

// MARK: - Database Conversion

extension SignupStep {

    /// Converts a raw database step string into a typed SignupStep.
    ///
    /// Returns nil if the stored value is invalid.
    static func from(_ raw: String) -> SignupStep? { // Centralizes safe decoding of draft.currentStep values.
        return SignupStep(rawValue: raw) // Uses Swift's RawRepresentable initializer.
    }

}
