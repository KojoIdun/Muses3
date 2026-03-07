import Vapor // Needed for Client, Abort, HTTP requests, headers, and URI handling used to talk to SendGrid.
import Foundation // Needed for JSONSerialization, string trimming, and general Foundation data handling.

/// Infrastructure email-delivery service.
///
/// This service owns transport/vendor concerns only.
/// Authentication rules stay in `AuthService`, while this type handles:
/// - request construction
/// - authorization headers
/// - payload encoding
/// - delivery-status validation
///
/// Production-grade pattern:
/// - initialize the service with an injected Vapor `Client`
/// - keep external-provider logic out of auth/domain services
/// - fail fast if required configuration is missing
struct EmailService { // Stateless value type is appropriate because this service only wraps immutable dependencies and pure request execution.

    let client: any Client // Injected HTTP client used to communicate with the external email provider.
    let apiKey: String // Provider API key loaded from environment so secrets are not hardcoded into source.
    let fromEmail: String // Sender email used in the outbound provider payload so sender identity is centralized.
    let fromName: String // Sender display name used in the outbound provider payload for consistent branding.

    init(client: any Client) { // Dependency-injection initializer keeps the service testable and decoupled from global state.
        self.client = client // Store the injected client because all outbound HTTP transport depends on it.
        self.apiKey = Environment.get("SENDGRID_API_KEY") ?? "" // Read API key from environment because secrets must not live in source control.
        self.fromEmail = Environment.get("SENDGRID_FROM_EMAIL") ?? "tenkojo@gmail.com" // Allow sender email override by environment while preserving a development fallback.
        self.fromName = Environment.get("SENDGRID_FROM_NAME") ?? "Muses" // Allow sender name override by environment while preserving a sane default.
    }

    /// Sends a verification code email.
    ///
    /// This method is intentionally focused only on transport:
    /// - sanitize outbound destination
    /// - validate configuration presence
    /// - build provider payload
    /// - execute provider request
    /// - validate provider response
    func sendVerificationCode( // Transport-only method that can later be reused by signup, login verification, and password reset flows.
        to email: String, // Destination email address that should receive the verification code.
        code: String // Raw one-time verification code that will be rendered into the email body.
    ) async throws { // Throws if configuration is missing, payload encoding fails, network fails, or provider rejects the request.

        let sanitizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines) // Trim whitespace to avoid malformed-recipient issues caused by copy/paste or DB inconsistencies.
        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines) // Trim code defensively so the rendered message contains only the intended OTP text.

        guard sanitizedEmail.isEmpty == false else { // Reject empty destinations because sending to blank recipients is always invalid.
            throw Abort(.internalServerError, reason: "Verification email destination missing.") // Treat as server/config/data integrity issue, not client error.
        }

        guard sanitizedCode.isEmpty == false else { // Reject empty codes because that would indicate a broken upstream auth flow.
            throw Abort(.internalServerError, reason: "Verification code missing.") // Treat as server-side integrity issue.
        }

        guard apiKey.isEmpty == false else { // Fail fast when SendGrid is not configured so the system does not silently attempt unauthorized requests.
            throw Abort(.internalServerError, reason: "Email provider not configured.") // Clear server-side failure message for logs and local debugging.
        }

        let body: [String: Any] = [ // Construct provider payload using Foundation-compatible JSON primitives because SendGrid expects JSON.
            "personalizations": [[ // Personalizations array defines who receives the email and how the provider applies the message.
                "to": [["email": sanitizedEmail]] // Single-recipient delivery payload using the sanitized destination email.
            ]],
            "from": [ // Sender block defines the email identity users see in their inbox.
                "email": fromEmail, // Sender email sourced from environment/default configuration.
                "name": fromName // Sender display name sourced from environment/default configuration.
            ],
            "subject": "Your Muses verification code", // Subject line makes the purpose of the email immediately clear to the recipient.
            "content": [[ // Content array allows provider-compatible multi-part content; here we keep it simple with plain text.
                "type": "text/plain", // Plain-text email content keeps delivery simple and avoids unnecessary HTML complexity at this stage.
                "value": "Your verification code is: \(sanitizedCode)" // Message body contains the OTP the user must enter back into the app.
            ]]
        ]

        let encodedBody = try JSONSerialization.data(withJSONObject: body) // Encode JSON once up front so body-encoding failures are caught before outbound request execution.

        let response = try await client.post( // Execute POST to SendGrid's mail-send endpoint using the injected Vapor client.
            URI(string: "https://api.sendgrid.com/v3/mail/send") // Fully qualified HTTPS URI ensures encrypted transport to the provider.
        ) { request in // Configure the outbound request in Vapor's request-builder closure.
            request.headers.bearerAuthorization = BearerAuthorization(token: apiKey) // Attach bearer token so SendGrid authorizes the request.
            request.headers.contentType = .json // Explicitly mark content type as JSON so provider interprets the payload correctly.
            request.body = .init(data: encodedBody) // Attach the pre-encoded JSON payload as the outbound request body.
        }

        print("EmailService: SendGrid status =", response.status) // Temporary debug log to verify provider acceptance path.
        print("EmailService: sending verification email to =", sanitizedEmail) // Temporary debug log to verify final recipient being used.

        if var responseBody = response.body, let responseString = responseBody.readString(length: responseBody.readableBytes) { // Read optional provider response body for debugging if any body is present.
            print("EmailService: SendGrid response body =", responseString) // Temporary debug log to expose provider error details during troubleshooting.
        }

        guard response.status == .accepted else { // SendGrid returns 202 Accepted on successful acceptance of the email send request.
            throw Abort(.internalServerError, reason: "SendGrid email failed.") // Surface provider failure to caller so auth flow can fail safely and visibly.
        }
    }
}