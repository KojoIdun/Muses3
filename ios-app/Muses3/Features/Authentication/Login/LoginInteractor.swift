//
//  LoginInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  VIPER Interactor for the Login module.
//  validate input -> call API -> start session -> report outcome.
//

import Foundation // Needed for async/await and general utilities.
import Combine // Safe for future cancellation; not required right now but fine to keep.

protocol LoginInteracting: AnyObject { // Presenter depends on this contract for testability.
    func login(rawUsername: String, rawPassword: String) async throws -> LoginResponseDTO// Async/throws so presenter can show loading + errors.
}

final class LoginInteractor: LoginInteracting { // Final locks behavior and improves performance.

    // MARK: - Dependencies

    private let sessionManager: any SessionManaging // Session manager is the single source of truth for auth state.
    private let apiClient: any APIClient // API client performs the actual network call to Vapor.
    private let telemetry: AuthenticationFeatureTelemetry

    // MARK: - Init

    init( // Dedicated init ensures dependencies are always injected.
        sessionManager: any SessionManaging, // Injected so interactor doesn’t depend on concrete SessionManager.
        apiClient: any APIClient, // Injected so we can swap real network with mocks in unit tests.
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.sessionManager = sessionManager // Store dependency for mutating global session.
        self.apiClient = apiClient // Store dependency for performing login request.
        self.telemetry = telemetry
    }

    // MARK: - Use Case

    func login(rawUsername: String, rawPassword: String) async throws -> LoginResponseDTO{ // Presenter calls when user taps login.
        telemetry.interactorOperationStarted(flow: "login", operation: "authenticate", metadata: ["identifier_kind": identifierKind(for: rawUsername.trimmingCharacters(in: .whitespacesAndNewlines)).rawValue])

        // 1) Build raw input snapshot (untrusted).
        let raw = LoginEntity.RawInput( // Centralize validation rules in the entity.
            username: rawUsername, // Direct user input.
            password: rawPassword // Direct user input.
        )

        // 2) Validate + normalize.
        let validated = try LoginEntity.validate(raw) // Must enforce lowercase username and remove invisible separators.
        telemetry.loginStarted(identifierKind: identifierKind(for: validated.username))

        // 3) Build DTO for backend boundary.
        let requestDTO = LoginRequestDTO( // DTO exists only for client-server boundary.
            username: validated.username, // Normalized username (lowercase policy).
            password: validated.password // Validated password (case preserved).
        )

        // 4) Call backend.
        let responseDTO: LoginResponseDTO
        do {
            responseDTO = try await apiClient.authenticate(requestDTO) // Real call to /auth/login.
        } catch {
            telemetry.interactorOperationFailed(flow: "login", operation: "authenticate", reason: "authenticate_request_failed", metadata: ["identifier_kind": identifierKind(for: rawUsername.trimmingCharacters(in: .whitespacesAndNewlines)).rawValue])
            throw error
        }

        // 5) Map DTO -> Domain/Application boundary types.
        guard let userID = UserID(responseDTO.userId) else { // Enforce strong typing for IDs.
            throw LoginError.invalidServerResponse // Fail safely if server returns malformed ID.
        }

        // 6) Start session WITH token.
        //
        // This is the key missing piece now that backend returns a token.
        // Your SessionManager must store the token (Keychain/AuthTokenStore) so future API calls can auth.
        
        if !responseDTO.verificationRequired {
            
            /// Ensure the backend actually returned an access token.
            /// If not, something is inconsistent in the server contract.
            guard let token = responseDTO.accessToken else {
                telemetry.interactorOperationFailed(flow: "login", operation: "authenticate", reason: "missing_token", metadata: ["verification_required": String(responseDTO.verificationRequired)])
                throw LoginError.invalidServerResponse
            }

            /// Start authenticated session.
            /// SessionManager will persist the token and publish auth state change.
            if let expiresAt = responseDTO.accessTokenExpiresAt {
                sessionManager.startSession(
                    for: userID,
                    token: token,
                    issuedAt: Date(),
                    expiresAt: expiresAt
                )
            } else {
                sessionManager.startSession(
                    for: userID,
                    token: token
                )
            }

            // Persist the refresh token so the app can silently rotate the access
            // token before it expires without requiring the user to log in again.
            if let refreshToken = responseDTO.refreshToken,
               refreshToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                sessionManager.tokenStore.saveRefreshToken(refreshToken)
            }
        }

        if responseDTO.verificationRequired {
            telemetry.loginVerificationRequired(
                userID: userID,
                response: responseDTO
            )
        } else {
            telemetry.loginSucceeded(
                userID: userID,
                response: responseDTO
            )
        }
        telemetry.interactorOperationSucceeded(
            flow: "login",
            operation: "authenticate",
            metadata: AuthenticationTelemetryResponseMetadata.login(from: responseDTO)
        )
        return responseDTO
    }

    private func identifierKind(for normalizedIdentifier: String) -> AuthenticationFeatureTelemetry.LoginIdentifierKind {
        if normalizedIdentifier.contains("@") {
            return .email
        }

        if normalizedIdentifier.allSatisfy(\.isNumber) {
            return .phone
        }

        return .username
    }
}

enum LoginError: Error, Sendable, Equatable { // Interactor-level errors (not UI strings).
    case invalidServerResponse // Used when server data is unusable or malformed.
}
