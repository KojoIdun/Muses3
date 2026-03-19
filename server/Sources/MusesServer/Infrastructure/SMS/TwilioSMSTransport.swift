import Vapor
import Foundation

struct TwilioSMSTransport: SMSTransport {

    let client: any Client
    let accountSID: String
    let authToken: String
    let fromNumber: String

    init(client: any Client) throws {

        self.client = client

        guard
            let sid = Environment.get("TWILIO_ACCOUNT_SID"),
            let token = Environment.get("TWILIO_AUTH_TOKEN"),
            let from = Environment.get("TWILIO_PHONE_NUMBER")
        else {
            throw Abort(.internalServerError, reason: "Twilio SMS transport is not fully configured.")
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
