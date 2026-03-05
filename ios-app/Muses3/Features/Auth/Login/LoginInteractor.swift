//
//  LoginInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  VIPER Interactor for the Login module.
//  The interactor owns the login use-case:
//  validate input -> call API -> start session -> report outcome.
//


import Foundation // Needed for Date parsing and general utilities used in async flows.

// IMPORTANT:
// These imports assume your project modules are in the same target.
// If Xcode complains, keep `import Foundation` only and rely on same-target visibility.
import Combine // Used if you later add cancellation or publishers; safe to include now for evolution.

/// Contract the Presenter uses to request login work.
/// Keeping this as a protocol makes the Presenter testable.
protocol LoginInteracting: AnyObject { // AnyObject ensures reference semantics so we can share one interactor instance.

    /// Performs login using raw user input (untrusted).
    /// Interactor will sanitize + validate, then call the API, then start the session.
    func login(rawUsername: String, rawPassword: String) async throws // Async/throws so UI can show loading and errors.
}

/// Concrete login interactor.
/// Depends on protocols (not concrete types) so we can test and swap implementations.
final class LoginInteractor: LoginInteracting { // Final for performance and to lock behavior for VIPER boundaries.

    // MARK: - Dependencies

    private let sessionManager: any SessionManaging // Used to start a session on successful login.
    private let apiClient: any APIClient // Used to talk to the backend through the Infrastructure protocol.

    // MARK: - Init

    init( // Dedicated initializer ensures dependencies are always provided.
        sessionManager: any SessionManaging, // Injected so we don’t directly depend on SessionManager concrete type.
        apiClient: any APIClient // Injected so we can swap real network for mocks in tests.
    ) {
        self.sessionManager = sessionManager // Store dependency needed to mutate global auth state.
        self.apiClient = apiClient // Store dependency needed to perform the network call.
    }

    // MARK: - Use Case

    func login(rawUsername: String, rawPassword: String) async throws { // Presenter calls this when user taps Login.

        // 1) Build raw input snapshot (untrusted).
        let raw = LoginEntity.RawInput( // Create raw container so validation is centralized in the entity.
            username: rawUsername, // Pass through what the user typed/pasted.
            password: rawPassword // Pass through what the user typed/pasted.
        )

        // 2) Validate + normalize.
        let validated = try LoginEntity.validate(raw) // Throws a SINGLE Error value (never an array).

        // 3) Call backend via DTO boundary.
        //
        // We assume AuthDTO.swift defines these types (per your build spec):
        // - LoginRequestDTO(email/password OR username/password)
        // - LoginResponseDTO(userId/sessionId/expiresAt)
        //
        // If your DTO uses `email` instead of `username`, rename the field in THIS ONE LINE
        // (do not change validation rules).
        let requestDTO = LoginRequestDTO( // DTO exists only to cross the process boundary to Vapor.
            username: validated.username, // Use normalized lowercase username (your app policy).
            password: validated.password // Use validated password (never lowercased).
        )

        let responseDTO = try await apiClient.authenticate(requestDTO) // Execute the call through the protocol.

        // 4) Map DTO -> Domain/Application boundary types.
        //
        // Your SessionManaging.startSession(for:) only takes UserID right now,
        // so we only require a valid userId to complete the vertical slice.
        guard let userID = UserID(responseDTO.userId) else { // Convert backend string to strong UserID.
            throw LoginError.invalidServerResponse // Fail safely if server returns malformed IDs.
        }

        // 5) Start session (this will trigger AppCoordinator to route to home).
        sessionManager.startSession(for: userID) // Single source of truth: session change drives navigation.
        print("SESSION STARTED:", userID)
    }
}

// MARK: - LoginError (Interactor-Level)

// NOTE:
// This is an interactor-level error, not a UI string.
// The Presenter decides what to display.
enum LoginError: Error, Sendable, Equatable { // Conforms to Error so it can be thrown and handled cleanly.
    case invalidServerResponse // Used when decoding/mapping returns unexpected or invalid values.
}
