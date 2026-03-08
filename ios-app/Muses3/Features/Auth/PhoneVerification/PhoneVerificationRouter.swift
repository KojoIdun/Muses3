//
//  PhoneVerificationRouter.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Router placeholder for the PhoneVerification feature.
//  Routing in the current auth slice is session-driven,
//  so this router remains intentionally minimal for now.
//

import Foundation // Needed for basic Swift type usage and file consistency with other router files.

// MARK: - PhoneVerificationRouting

protocol PhoneVerificationRouting: AnyObject { // AnyObject keeps the contract reference-based and future-extensible.
    func navigateAfterVerification() // Placeholder hook for future feature-specific routing if needed.
}

// MARK: - PhoneVerificationRouter

final class PhoneVerificationRouter: PhoneVerificationRouting { // Final keeps routing behavior predictable in this vertical slice.

    init() { // Empty initializer is sufficient because this router currently has no dependencies.
        // Intentionally empty because session state and app-level routing currently drive post-verification navigation.
    }

    func navigateAfterVerification() { // Placeholder for future dedicated routing logic if this slice later needs it.
        // Intentionally empty because successful verification currently transitions via SessionManager and AppRoot flow.
    }
}
