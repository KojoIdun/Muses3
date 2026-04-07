import Foundation // Needed because this file uses domain identifier types and should remain platform-agnostic.

/// Represents every top-level navigation destination in the application.
///
/// This enum lives in the Application layer because it controls
/// application flow, not domain business logic.
///
/// It must remain technology-agnostic, so no SwiftUI imports belong here.
public enum AppRoute: Hashable, Sendable { // Hashable supports navigation state storage, Sendable keeps concurrency explicit.

    /// The unauthenticated landing screen.
    case landing // Root route when there is no authenticated session.

    /// The unauthenticated login screen.
    case login // Pushed from landing when the user chooses to sign in.

    /// The authenticated home screen.
    case home(userID: UserID) // Home always requires user context so navigation never loses identity.

    /// Profile route.
    case profile(userID: UserID) // Strongly typed user identity prevents invalid profile navigation.

    /// Email verification route.
    case emailVerification(userID: UserID, challenge: VerificationChallengeState? = nil) // Existing route used when the backend requires email verification.

    /// Phone verification route.
    case phoneVerification(userID: UserID, challenge: VerificationChallengeState? = nil) // New route used when the backend requires phone verification.
    
    case verificationMethodSelection(userID: UserID, methods:[String])
    
    case signupBirthday

    /// Temporary placeholder route for forgot-password flow until backend endpoint is available.
    case forgotPasswordPlaceholder
}
