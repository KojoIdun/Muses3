import Foundation // Needed for string validation utilities
import Vapor // Provides Abort errors and logging
import SwiftSMTP // SMTP client library used to send emails

/// Service responsible for sending transactional emails.
///
/// This service is intentionally isolated so that switching
/// to SendGrid, SES, or Postmark later requires modifying
/// only this file.
struct EmailService {

    /// Sends a verification code email.
    ///
    /// - Parameters:
    ///   - to: destination email address
    ///   - code: raw verification code
    ///
    /// - Throws:
    ///   - Abort(.badRequest) if email format is invalid
    ///   - Abort(.internalServerError) if SMTP send fails
    static func sendVerificationCode(
        to email: String,
        code: String
    ) async throws {

        // MARK: Validate email

        // Basic sanity validation to prevent sending to malformed addresses.
        // Full RFC validation is unnecessary here because upstream user
        // creation should already validate email format.
        guard email.contains("@"), email.contains(".") else {
            throw Abort(.badRequest, reason: "Invalid email address.")
        }

        // MARK: SMTP Configuration

        /// MailHog SMTP host (local testing SMTP server)
        let hostname = "localhost"

        /// MailHog SMTP port
        let port: Int32 = 1025

        /// SwiftSMTP SMTP client instance.
        /// MailHog does not require authentication.
        let smtp = SMTP(
            hostname: hostname,
            email: Environment.get("SMTP_EMAIL") ?? "",
            password: Environment.get("SMTP_PASSWORD") ?? "",
            port: port
        )

        // MARK: Construct Email Message

        /// Sender identity displayed in the email.
        let fromUser = Mail.User(
            name: "Muses",
            email: "noreply@muses.local"
        )

        /// Destination email address.
        let recipient = Mail.User(
            name: nil,
            email: email
        )

        /// Email subject line.
        let subject = "Your Muses verification code"

        /// Email body text.
        let body = """
        Your Muses verification code is:

        \(code)

        This code will expire in 10 minutes.

        If you did not request this login attempt,
        you can safely ignore this email.
        """

        /// Mail object representing the message to send.
        let mail = Mail(
            from: fromUser,
            to: [recipient],
            subject: subject,
            text: body
        )

        // MARK: Send Email

        do {

            /// SwiftSMTP uses a callback-based API.
            /// We wrap it in Swift concurrency so this function
            /// remains async and works with Vapor's async request handlers.
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in

                smtp.send(mail) { error in

                    /// If SwiftSMTP returns an error we convert it
                    /// to a Vapor Abort so HTTP clients receive
                    /// a proper server error.
                    if let error = error {

                        print("EMAIL SEND FAILURE:", error)

                        continuation.resume(
                            throwing: Abort(
                                .internalServerError,
                                reason: "Failed to send verification email."
                            )
                        )

                    } else {

                        /// Resume execution when the email was sent successfully.
                        continuation.resume(returning: ())
                    }
                }
            }

        } catch {

            /// If anything fails during the async wrapper,
            /// convert it to a Vapor-compatible error.
            throw Abort(
                .internalServerError,
                reason: "Failed to send verification email."
            )
        }
    }
}