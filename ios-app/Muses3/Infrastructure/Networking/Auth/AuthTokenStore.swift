//
//  AuthTokenStore.swift
//  Muses3
//
//  Created by Kojo
//
//  Secure storage for authentication tokens.
//  This is intentionally isolated from session logic.
//

import Foundation
import Security // Required for Keychain APIs.

// MARK: - AuthTokenStore

/// Responsible for persisting the authentication token securely.
///
/// This layer sits in Infrastructure because:
/// - It interacts with OS services (Keychain).
/// - It should not know anything about application session state.
/// - Networking code depends on it to attach Authorization headers.
final class AuthTokenStore {

    // MARK: - Keychain Constants

    /// Keychain service name used to namespace the token.
    /// Changing this would invalidate existing stored tokens.
    private let service = "com.muses.auth.token"

    /// Key used inside the service.
    private let account = "authToken"

    // MARK: - Save Token

    /// Saves a token securely in the Keychain.
    ///
    /// If a token already exists it will be replaced.
    func save(_ token: String) {

        let tokenData = Data(token.utf8)

        // Remove existing item first (avoids duplicates)
        clear()

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: tokenData
        ]

        SecItemAdd(query as CFDictionary, nil)
    }

    // MARK: - Read Token

    /// Retrieves the stored token if it exists.
    func read() -> String? {

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?

        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess else {
            return nil
        }

        guard let data = result as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    // MARK: - Delete Token

    /// Clears the stored token.
    func clear() {

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        SecItemDelete(query as CFDictionary)
    }
}

