import Vapor // Needed for Request, Application, and async networking.
import Fluent // Needed for database access if jobs need to query models later.

/// Represents a queued job responsible for sending verification emails.
/// Jobs allow email sending to occur outside the request lifecycle.
struct EmailVerificationJob: Codable { // Codable allows job payload to be serialized if queue persistence is added later.

    let email: String // Destination email address for verification delivery.
    let code: String // Raw verification code to include in the email message.

    /// Executes the job.
    func run(on app: Application) async throws { // Runs outside request lifecycle, using Application-level services.

        let emailService = EmailService(client: app.client) // Create email service using application HTTP client.

        try await emailService.sendVerificationCode(
            to: email,
            code: code
        )
    }
}