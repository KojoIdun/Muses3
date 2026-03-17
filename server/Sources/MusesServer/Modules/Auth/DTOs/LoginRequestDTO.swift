import Vapor // Provides `Content` so Vapor can decode this DTO from JSON request bodies

/// Request DTO for `POST /auth/login`.
/// This is the network contract the iOS app must match exactly.
/// We start with `username` to match your current iOS DTO without breaking anything.
/// Later we can evolve this to `identifier` (username/email/phone) without changing internal VIPER naming.
struct LoginRequestDTO: Content, Sendable {

    /// Login identifier (username/email/phone) normalized on the client and server before lookup.
    /// Keeping the field name `username` for request-body compatibility with existing clients.
    let username: String

    /// Raw password sent over HTTPS.
    /// This will be verified against `users.password_hash` using bcrypt.
    let password: String
}
