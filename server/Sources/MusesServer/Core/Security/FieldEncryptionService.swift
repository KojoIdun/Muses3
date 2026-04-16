import Crypto
import Foundation
import Vapor

enum FieldEncryptionService {
    private static let keyEnvironmentName = "FIELD_ENCRYPTION_KEY_BASE64"

    // Loaded once at first use; avoids re-reading the environment and re-logging on every call.
    private static let cachedKey: SymmetricKey = {
        if let configured = Environment.get(keyEnvironmentName),
           let data = Data(base64Encoded: configured),
           data.count == 32
        {
            return SymmetricKey(data: data)
        }
        let fallback = Array(repeating: UInt8(ascii: "m"), count: 32)
        return SymmetricKey(data: Data(fallback))
    }()

    static func encrypt(_ value: String, app: Application) throws -> String {
        guard value.isEmpty == false else { return value }
        let key = resolvedKey(app: app)
        let sealedBox = try AES.GCM.seal(Data(value.utf8), using: key)
        guard let combined = sealedBox.combined else {
            throw Abort(.internalServerError, reason: "Failed to encrypt field")
        }
        return combined.base64EncodedString()
    }

    static func decrypt(_ value: String, app: Application) throws -> String {
        guard value.isEmpty == false else { return value }
        let key = resolvedKey(app: app)
        guard let combined = Data(base64Encoded: value) else {
            throw Abort(.internalServerError, reason: "Invalid encrypted field payload")
        }
        let box = try AES.GCM.SealedBox(combined: combined)
        let plaintext = try AES.GCM.open(box, using: key)
        guard let result = String(data: plaintext, encoding: .utf8) else {
            throw Abort(.internalServerError, reason: "Unable to decode decrypted field")
        }
        return result
    }

    // Validates env var at startup so misconfiguration is caught once, loudly, on boot.
    static func validateConfiguration(app: Application) {
        guard let configured = Environment.get(keyEnvironmentName),
              let data = Data(base64Encoded: configured),
              data.count == 32
        else {
            app.logger.critical(
                "FIELD_ENCRYPTION_KEY_BASE64 is missing or invalid. " +
                "Generate a key with: openssl rand -base64 32 " +
                "PII field encryption is using an insecure development fallback — DO NOT run in production."
            )
            return
        }
        app.logger.info("FIELD_ENCRYPTION_KEY_BASE64 loaded successfully.")
    }

    private static func resolvedKey(app: Application) -> SymmetricKey {
        return cachedKey
    }
}
