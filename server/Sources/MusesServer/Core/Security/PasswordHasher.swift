import Foundation // Needed for String handling and future-proofing for data conversions
import Vapor // Provides `Bcrypt` which we use for password hashing and verification

/// Centralized password hashing + verification.
/// This prevents bugs where different endpoints hash/verify differently.
enum PasswordHasher { // Using an enum namespace prevents instantiation and keeps API simple

    /// Hashes a plaintext password using bcrypt.
    /// - Important: This must be used any time we store a password in the database.
    static func hash(plaintext: String) throws -> String { // Throws because bcrypt can fail in low-resource/invalid input situations
        let trimmed = plaintext.trimmingCharacters(in: .whitespacesAndNewlines) // Sanitizes user input so accidental spaces don’t create unusable passwords
        guard trimmed.isEmpty == false else { // Prevents hashing empty passwords which would be a security hole
            throw Abort(.badRequest, reason: "Password must not be empty.") // Client-input validation error
        }
        guard trimmed.count >= AuthPolicy.Signup.minimumPasswordLength else { // Basic security floor; adjust later via policy config
            throw Abort(.badRequest, reason: "Password must be at least \(AuthPolicy.Signup.minimumPasswordLength) characters.") // Enforces minimum complexity early
        }
        
        return try Bcrypt.hash(trimmed) // Produces `$2b$...` hash string that we store in `users.password_hash`
    }

    /// Verifies a plaintext password against a bcrypt hash from the database.
    /// - Returns: true if the password matches, false otherwise.
    static func verify(plaintext: String, hash: String) throws -> Bool { // Throws if hash format is invalid or bcrypt fails
        let trimmed = plaintext.trimmingCharacters(in: .whitespacesAndNewlines) // Ensures consistent verification even if user adds accidental whitespace
        guard trimmed.isEmpty == false else { // Empty should never match; also avoids unnecessary bcrypt work
            return false // Returning false (not throwing) makes login failures consistent and avoids leaking info
        }
        guard hash.isEmpty == false else { // If DB is corrupted/missing hash, do not crash
            return false // Treat as non-match
        }
        return try Bcrypt.verify(trimmed, created: hash) // True when plaintext corresponds to stored bcrypt hash
    }
}
