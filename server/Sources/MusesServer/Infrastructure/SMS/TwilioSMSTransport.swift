import Vapor
import Foundation

struct TwilioSMSTransport: SMSTransport {

    let client: any Client
    let accountSID: String
    let authToken: String
    let fromNumber: String

    static var hasRequiredEnvironment: Bool {
        Environment.get("TWILIO_ACCOUNT_SID")?.isEmpty == false &&
        Environment.get("TWILIO_AUTH_TOKEN")?.isEmpty == false &&
        Environment.get("TWILIO_PHONE_NUMBER")?.isEmpty == false
    }

    init(client: any Client) {

        self.client = client

        guard
            let sid = Environment.get("TWILIO_ACCOUNT_SID"),
            sid.isEmpty == false,
            let token = Environment.get("TWILIO_AUTH_TOKEN"),
            token.isEmpty == false,
            let from = Environment.get("TWILIO_PHONE_NUMBER"),
            from.isEmpty == false
        else {
            preconditionFailure("TwilioSMSTransport requires TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, and TWILIO_PHONE_NUMBER.")
        }

        self.accountSID = sid
        self.authToken = token
        self.fromNumber = from
    }

    func sendVerificationCode(
        to phone: String,
        code: String
    ) async throws {

        let url = URI(
            string: "https://api.twilio.com/2010-04-01/Accounts/\(accountSID)/Messages.json"
        )

        let authString = "\(accountSID):\(authToken)"
        let authData = authString.data(using: .utf8)!
        let base64Auth = authData.base64EncodedString()

        let message = "Your Muses verification code is: \(code)"

        let body = [
            "To": phone,
            "From": fromNumber,
            "Body": message
        ]

        let encodedBody = try URLEncodedFormEncoder().encode(body)

        let response = try await client.post(url) { req in

            req.headers.add(
                name: .authorization,
                value: "Basic \(base64Auth)"
            )

            req.headers.add(
                name: .contentType,
                value: "application/x-www-form-urlencoded"
            )

            req.body = .init(string: encodedBody)
        }

        guard response.status == HTTPResponseStatus.ok || 
        response.status == HTTPResponseStatus.created else {
            throw Abort(.internalServerError, reason: "Twilio SMS failed")
        }
    }
}
