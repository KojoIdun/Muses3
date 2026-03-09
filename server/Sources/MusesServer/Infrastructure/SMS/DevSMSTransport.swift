import Vapor

/// Development transport that prints SMS codes to the server log.
/// This allows testing the full auth flow without sending real SMS.
struct DevSMSTransport: SMSTransport {

    func sendVerificationCode(
        to phone: String,
        code: String
    ) async throws {

        print("""
        ================================
        📱 DEV SMS VERIFICATION
        Phone: \(phone)
        Code:  \(code)
        ================================
        """)
    }
}

