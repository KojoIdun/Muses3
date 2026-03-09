import Vapor

/// Defines the behavior required to send an SMS message.
/// Using a protocol allows different implementations for
/// development, testing, and production transports.
protocol SMSTransport {

    /// Sends an SMS verification code to a destination phone number.
    ///
    /// - Parameters:
    ///   - phone: The destination phone number.
    ///   - code: The verification code to deliver.
    func sendVerificationCode(
        to phone: String,
        code: String
    ) async throws
}