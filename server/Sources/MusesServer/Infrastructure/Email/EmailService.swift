import Vapor
import Foundation

struct EmailService {

    let client: any Client
    let apiKey: String
    let fromEmail: String
    let fromName: String

    init(client: any Client) {
        self.client = client
        self.apiKey = Environment.get("SENDGRID_API_KEY") ?? ""
        self.fromEmail = Environment.get("SENDGRID_FROM_EMAIL") ?? "tenkojo@gmail.com"
        self.fromName = Environment.get("SENDGRID_FROM_NAME") ?? "Muses"
    }

    func sendVerificationCode(
        to email: String,
        code: String
    ) async throws {

        let sanitizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)

        print("EmailService sending verification email to:", sanitizedEmail)
        print("Verification code:", sanitizedCode)

        guard sanitizedEmail.isEmpty == false else {
            throw Abort(.internalServerError, reason: "Verification email destination missing.")
        }

        guard sanitizedCode.isEmpty == false else {
            throw Abort(.internalServerError, reason: "Verification code missing.")
        }

        guard apiKey.isEmpty == false else {
            throw Abort(.internalServerError, reason: "Email provider not configured.")
        }

        let body: [String: Any] = [
            "personalizations": [[
                "to": [["email": sanitizedEmail]]
            ]],
            "from": [
                "email": fromEmail,
                "name": fromName
            ],
            "subject": "Your Muses verification code",
            "content": [[
                "type": "text/plain",
                "value": "Your verification code is: \(sanitizedCode)"
            ]]
        ]

        let encodedBody = try JSONSerialization.data(withJSONObject: body)

        let response = try await client.post(
            URI(string: "https://api.sendgrid.com/v3/mail/send")
        ) { request in
            request.headers.bearerAuthorization = BearerAuthorization(token: apiKey)
            request.headers.contentType = .json
            request.body = .init(data: encodedBody)
        }

        // DEBUG LOGGING
        print("SendGrid status:", response.status)

        if let responseBody = response.body {
            let buffer = responseBody.readableBytesView
            if let string = String(bytes: buffer, encoding: .utf8) {
                print("SendGrid response body:", string)
            }
        }

        guard response.status == HTTPResponseStatus.accepted else {
            throw Abort(.internalServerError, reason: "SendGrid email failed.")
        }
    }
}