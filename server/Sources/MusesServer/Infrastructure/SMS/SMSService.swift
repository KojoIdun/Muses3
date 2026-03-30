import Vapor

struct SMSService {

    let transport: any SMSTransport

    init(client: any Client) {

        /// Choose transport depending on environment

        if Environment.get("SMS_PROVIDER") == "twilio",
           TwilioSMSTransport.hasRequiredEnvironment {

            transport = TwilioSMSTransport(client: client)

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
