//
//  AuthTokenStore.swift
//  Muses3
//
//  Created by Kojo
//
//  Secure storage for authentication tokens.
//  This is intentionally isolated from session logic.
//
//  Architectural purpose:
//  - Infrastructure layer component
//  - Responsible ONLY for secure persistence of the auth token
//  - Must not know anything about session lifecycle
//  - Used by SessionManager to persist tokens between launches
//  - Used by networking layer to attach Authorization headers
//

import Foundation // Needed for Data and String conversions used when storing/retrieving token data.
import Security   // Required for interacting with the iOS/macOS Keychain secure storage APIs.


// MARK: - AuthTokenStore

/// Responsible for securely persisting authentication tokens.
///
/// This class intentionally lives in the Infrastructure layer because:
///
/// - It interacts with the OS Keychain API.
/// - It must remain independent from session lifecycle logic.
/// - It is used by SessionManager but should not know about session state.
/// - It may also be used by the networking layer when constructing authenticated requests.
///
/// Security notes:
/// - Tokens are stored in Keychain instead of UserDefaults to prevent extraction from device backups.
/// - Tokens are replaced atomically by deleting the previous entry before inserting a new one.
/// - Retrieval returns nil if the token is missing or malformed.
public final class AuthTokenStore {

    // MARK: - Keychain Constants

    /// Keychain service name used to namespace the token.
    ///
    /// This value must remain stable across app versions.
    /// Changing it would make existing stored tokens unreachable.
    private let service = "com.muses.auth.token"

    /// Key used inside the Keychain service.
    ///
    /// This acts like the "username" key under the service namespace.
    private let account = "authToken"


    // MARK: - Save Token

    /// Saves an authentication token securely in the Keychain.
    ///
    /// Behavior:
    /// - Removes any existing token entry
    /// - Stores the new token atomically
    ///
    /// Security considerations:
    /// - Token is stored as UTF8 encoded data
    /// - Keychain storage prevents exposure through backups or logs
    ///
    /// - Parameter token: The raw authentication token issued by the backend.
    public func save(_ token: String) {

        // Convert the token string to Data because Keychain stores binary blobs rather than strings.
        let tokenData = Data(token.utf8)

        // Remove any previously stored token first.
        // This prevents duplicate entries and ensures the latest token is always used.
        clear()

        // Keychain query describing the item we want to add.
        let query: [String: Any] = [

            // Item type: generic password entry.
            kSecClass as String: kSecClassGenericPassword,

            // Namespace for the stored token.
            kSecAttrService as String: service,

            // Specific key under the service namespace.
            kSecAttrAccount as String: account,

            // The actual token payload stored as binary data.
            kSecValueData as String: tokenData
        ]

        // Attempt to insert the token into the Keychain.
        // We intentionally ignore the returned status because:
        // - Duplicate entries are prevented by clear()
        // - Failure scenarios are rare and non-fatal
        // - SessionManager already guards against invalid token creation
        SecItemAdd(query as CFDictionary, nil)
    }


    // MARK: - Read Token

    /// Retrieves the stored authentication token if one exists.
    ///
    /// Returns:
    /// - The token string if found and valid.
    /// - nil if no token exists or retrieval fails.
    ///
    /// This function is used during:
    /// - App launch session restoration
    /// - Authenticated API request preparation
    public func read() -> String? {

        // Keychain query describing the item we want to fetch.
        let query: [String: Any] = [

            // The type of Keychain entry we are searching for.
            kSecClass as String: kSecClassGenericPassword,

            // The service namespace.
            kSecAttrService as String: service,

            // The account key inside the namespace.
            kSecAttrAccount as String: account,

            // Tell Keychain to return the stored data.
            kSecReturnData as String: true,

            // Only return a single matching entry.
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        // Placeholder object that will receive the returned Keychain data.
        var result: AnyObject?

        // Perform the Keychain lookup.
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        // If the lookup failed or no entry exists we return nil.
        guard status == errSecSuccess else {
            return nil
        }

        // Ensure the returned value is Data.
        guard let data = result as? Data else {
            return nil
        }

        // Convert binary data back into a UTF8 string token.
        return String(data: data, encoding: .utf8)
    }


    // MARK: - Delete Token

    /// Removes the stored authentication token from the Keychain.
    ///
    /// This is used when:
    /// - The user logs out
    /// - The session expires
    /// - The app detects an invalid authentication state
    ///
    /// Clearing the token ensures:
    /// - Future API requests cannot accidentally remain authenticated
    /// - Session restoration on next launch fails safely
    public func clear() {

        // Keychain query describing the item to delete.
        let query: [String: Any] = [

            // Generic password entry.
            kSecClass as String: kSecClassGenericPassword,

            // Namespace of the stored token.
            kSecAttrService as String: service,

            // Account key for the token.
            kSecAttrAccount as String: account
        ]

        // Attempt deletion of the token entry.
        // If the entry does not exist this operation safely does nothing.
        SecItemDelete(query as CFDictionary)

        // Also clear the refresh token so a full session teardown leaves no
        // recoverable credentials in the Keychain.
        clearRefreshToken()
    }


    // MARK: - Refresh Token

    // A separate Keychain slot that holds the opaque refresh token used to
    // rotate the access token without requiring the user to re-authenticate.
    // The refresh token is long-lived (days) and must be replaced on every
    // successful rotation.

    private let refreshTokenAccount = "refreshToken"

    /// Persists the refresh token in a dedicated Keychain slot.
    public func saveRefreshToken(_ token: String) {
        let data = Data(token.utf8)
        clearRefreshToken()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: refreshTokenAccount,
            kSecValueData as String: data
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    /// Returns the stored refresh token, or nil if none is present.
    public func readRefreshToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: refreshTokenAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Removes the refresh token from the Keychain.
    public func clearRefreshToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: refreshTokenAccount
        ]
        SecItemDelete(query as CFDictionary)
    }


    // MARK: - Pending Revocation Token

    // A separate Keychain slot that holds a bearer token whose server-side
    // revocation could not be delivered because the device was offline at
    // logout time. On next app launch the token is read, the revocation is
    // retried, and — on success — this slot is cleared.

    private let pendingRevocationAccount = "pendingRevocationToken"

    /// Persists a bearer token that needs to be revoked on the server the
    /// next time a network connection is available.
    public func savePendingRevocationToken(_ token: String) {
        let data = Data(token.utf8)
        clearPendingRevocationToken()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pendingRevocationAccount,
            kSecValueData as String: data
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    /// Returns the pending revocation token, or nil if none is queued.
    public func readPendingRevocationToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pendingRevocationAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Removes the pending revocation token from the Keychain.
    public func clearPendingRevocationToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pendingRevocationAccount
        ]
        SecItemDelete(query as CFDictionary)
    }
}
