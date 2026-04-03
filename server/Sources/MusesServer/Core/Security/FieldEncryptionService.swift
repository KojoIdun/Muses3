import Crypto
import Foundation
import Vapor

enum FieldEncryptionService {
    private static let keyEnvironmentName = "FIELD_ENCRYPTION_KEY_BASE64"

    static func encrypt(_ value: String, app: Application) throws -> String {
        guard value.isEmpty == false else { return value }
        let key = try loadKey(app: app)
        let sealedBox = try AES.GCM.seal(Data(value.utf8), using: key)
        guard let combined = sealedBox.combined else {
            throw Abort(.internalServerError, reason: "Failed to encrypt field")
        }
        return combined.base64EncodedString()
    }

    static func decrypt(_ value: String, app: Application) throws -> String {
        guard value.isEmpty == false else { return value }
        let key = try loadKey(app: app)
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

    private static func loadKey(app: Application) throws -> SymmetricKey {
        if let configured = Environment.get(keyEnvironmentName),
           let data = Data(base64Encoded: configured),
           data.count == 32
        {
            return SymmetricKey(data: data)
        }

        app.logger.warning("FIELD_ENCRYPTION_KEY_BASE64 missing/invalid; using development fallback key")
        let fallback = Array(repeating: UInt8(ascii: "m"), count: 32)
        return SymmetricKey(data: Data(fallback))
    }
}
