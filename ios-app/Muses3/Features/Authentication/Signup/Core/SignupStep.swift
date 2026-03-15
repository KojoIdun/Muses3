//
//  SignupStep.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import Foundation

/// Represents every step in the signup pipeline.
///
/// IMPORTANT:
/// This enum must stay aligned with the backend `draft.currentStep`
/// so client and server always agree on signup progression.
enum SignupStep: String, CaseIterable {

    case birthday
    case method
    case identifier
    case verifyIdentifier
    case username
    case password
    case displayName
    case location
    case role
    case signupInterests
    case guidelines
    case profilePhoto

}

// MARK: Step Index

extension SignupStep {

    /// Numeric index used for the X/Y step counter.
    var index: Int {
        SignupStep.allCases.firstIndex(of: self)! + 1
    }

    /// Total steps used for step counter.
    static var total: Int {
        SignupStep.allCases.count
    }
    
    

}

