import Vapor

struct SMSService {

    let transport: any SMSTransport

    init(client: any Client) throws {

        /// Choose transport depending on environment

        if Environment.get("SMS_PROVIDER") == "twilio" {

            transport = try TwilioSMSTransport(client: client)

        } else {

            transport = DevSMSTransport()

        }
    }

    func sendVerificationCode(
        to phone: String,
        code: String
    ) async throws {

        try await transport.sendVerificationCode(
            to: phone,
            code: code
        )
    }
}
