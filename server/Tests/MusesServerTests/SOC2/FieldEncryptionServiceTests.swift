import Foundation
import XCTVapor
@testable import MusesServer

final class FieldEncryptionServiceTests: XCTestCase {
    override func tearDown() {
        unsetenv("FIELD_ENCRYPTION_KEY_BASE64")
    }

    func testRoundTripEncryptionAndDecryption() throws {
        setenv("FIELD_ENCRYPTION_KEY_BASE64", Data(repeating: 0x11, count: 32).base64EncodedString(), 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        let plaintext = "sensitive@example.com"
        let encrypted = try FieldEncryptionService.encrypt(plaintext, app: app)
        XCTAssertNotEqual(encrypted, plaintext)

        let decrypted = try FieldEncryptionService.decrypt(encrypted, app: app)
        XCTAssertEqual(decrypted, plaintext)
    }

    func testDecryptRejectsInvalidPayload() {
        setenv("FIELD_ENCRYPTION_KEY_BASE64", Data(repeating: 0x22, count: 32).base64EncodedString(), 1)

        let app = Application(.testing)
        defer { app.shutdown() }

        XCTAssertThrowsError(try FieldEncryptionService.decrypt("not-base64", app: app))
    }
}
