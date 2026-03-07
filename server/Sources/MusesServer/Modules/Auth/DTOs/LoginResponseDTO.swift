import Vapor // Provides `Content` so Vapor can encode this DTO into JSON responses
import Foundation // Provides `UUID`

/// Response DTO for `POST /auth/login`.
/// This must include the issued session token so the iOS client can authenticate future requests.
struct LoginResponseDTO: Content, Sendable {

    /// The authenticated user's ID.
    /// iOS can decode this into a String (UUID string) and convert into its `UserID` domain type.
    let userId: UUID

    /// Opaque session token stored in the `sessions` table and returned to the client.
    let token: String?

    /// Indicates that the user must complete verification
    /// (email or phone) before the login process is finalized.
    ///
    /// The client should transition to the verification screen
    /// if this value is true.
    let verificationRequired: Bool
}