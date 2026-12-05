import Foundation
import Security

struct SignupDraftCheckpoint: Codable, Equatable {
    let draftId: UUID
    let credential: String

    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "Muses3.SignupDraft",
        kSecAttrAccount as String: "active"
    ]

    static func read() throws -> Self? {
        var attributes = query
        attributes[kSecReturnData as String] = true
        attributes[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(attributes as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        guard let data = result as? Data else { throw StoreError(status: errSecDecode) }
        return try JSONDecoder().decode(Self.self, from: data)
    }

    func save() throws {
        let data = try JSONEncoder().encode(self)
        let update = [kSecValueData as String: data]
        let status = SecItemUpdate(Self.query as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var attributes = Self.query
            attributes[kSecValueData as String] = data
            attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            try Self.check(SecItemAdd(attributes as CFDictionary, nil))
        } else {
            try Self.check(status)
        }
    }

    static func clear(draftId: UUID) throws {
        guard try read()?.draftId == draftId else { return }
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    private static func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else { throw StoreError(status: status) }
    }

    private struct StoreError: Error {
        let status: OSStatus
    }
}
