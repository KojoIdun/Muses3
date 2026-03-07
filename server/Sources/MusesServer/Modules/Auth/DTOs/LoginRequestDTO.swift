import Vapor // Provides `Content` so Vapor can decode this DTO from JSON request bodies

/// Request DTO for `POST /auth/login`.
/// This is the network contract the iOS app must match exactly.
/// We start with `username` to match your current iOS DTO without breaking anything.
/// Later we can evolve this to `identifier` (username/email/phone) without changing internal VIPER naming.
struct LoginRequestDTO: Content, Sendable {

    /// Username login identifier (lowercased on iOS after validation).
    /// Keeping the field name `username` for compatibility with your current iOS code.
    let username: String

    /// Raw password sent over HTTPS.
    /// This will be verified against `users.password_hash` using bcrypt.
    let password: String
}
